// Read-only audit of the saved local place, including its Zstandard or LZ4 chunks.
// Run from the repository root: bash scripts/qa/check_place_meshes.sh
use rbx_dom_weak::{
    types::{ContentType, Ref, Variant},
    ustr, Instance, WeakDom,
};
use std::collections::HashMap;
use std::{env, fs::File, io::BufReader, path::PathBuf, process::ExitCode};

fn instance_path(dom: &WeakDom, mut item: Ref) -> String {
    let mut path = Vec::new();
    while item != dom.root_ref() {
        let instance = dom.get_by_ref(item).expect("referent in DOM");
        path.push(instance.name.as_str());
        item = instance.parent();
    }
    path.reverse();
    path.join(".")
}

fn child(dom: &WeakDom, parent: Ref, name: &str) -> Result<Ref, String> {
    dom.get_by_ref(parent)
        .unwrap()
        .children()
        .iter()
        .copied()
        .find(|id| dom.get_by_ref(*id).unwrap().name == name)
        .ok_or_else(|| format!("Missing {name} under {}", instance_path(dom, parent)))
}

// The reflection database canonicalizes older ContentId aliases on decode.
// A file may also contain object-backed Content (e.g. an EditableMesh).
fn content(object: &Instance, keys: &[&str]) -> Result<Option<String>, String> {
    for &key in keys {
        let Some(v) = object.properties.get(&ustr(key)) else {
            continue;
        };
        let id = match v {
            Variant::Content(v) => match v.value() {
                ContentType::None => continue,
                ContentType::Uri(uri) => uri.clone(),
                ContentType::Object(id) => format!("object:{id}"),
                v => return Err(format!("Unknown content on {}.{key}: {v:?}", object.name)),
            },
            Variant::ContentId(id) => id.as_str().to_owned(),
            Variant::String(id) => id.clone(),
            _ => {
                return Err(format!(
                    "Unsupported content property {}.{key}: {v:?}",
                    object.name
                ))
            }
        };
        if !id.is_empty() {
            return Ok(Some(id));
        }
    }
    Ok(None)
}

fn visible(part: &Instance) -> Result<bool, String> {
    match part.properties.get(&ustr("Transparency")) {
        None => Ok(true),
        Some(Variant::Float32(value)) => Ok(*value < 1.0),
        v => Err(format!("Unknown Transparency on {}: {v:?}", part.name)),
    }
}

fn color_sources(dom: &WeakDom, mesh: &Instance) -> Result<Vec<String>, String> {
    let mut sources = Vec::new();
    if let Some(value) = content(mesh, &["TextureContent", "TextureID"])? {
        sources.push(format!("MeshPart {value}"));
    }
    for &id in mesh.children() {
        let part = dom.get_by_ref(id).unwrap();
        let value = match part.class.as_str() {
            "SurfaceAppearance" => content(part, &["ColorMapContent", "ColorMap"])?,
            "Decal" | "Texture" if visible(part)? => content(part, &["TextureContent", "Texture"])?,
            _ => None,
        };
        if let Some(value) = value {
            sources.push(format!("{} {} {value}", part.class, part.name));
        }
    }
    Ok(sources)
}

#[derive(Eq, Hash, PartialEq)]
struct Geometry {
    mesh: String,
    components: [u32; 15],
}

fn geometry(mesh: &Instance) -> Result<Geometry, String> {
    let mesh_id = content(mesh, &["MeshContent", "MeshId"])?
        .ok_or_else(|| format!("{} has no mesh asset", mesh.name))?;
    let Some(Variant::Vector3(size)) = mesh.properties.get(&ustr("Size")) else {
        return Err(format!("Missing Size on {}", mesh.name));
    };
    let Some(Variant::CFrame(frame)) = mesh.properties.get(&ustr("CFrame")) else {
        return Err(format!("Missing CFrame on {}", mesh.name));
    };
    let mut components = [0u32; 15];
    for (index, vec) in [
        *size,
        frame.position,
        frame.orientation.x,
        frame.orientation.y,
        frame.orientation.z,
    ]
    .into_iter()
    .enumerate()
    {
        for (offset, value) in [vec.x, vec.y, vec.z].into_iter().enumerate() {
            if !value.is_finite() {
                return Err(format!("Non-finite geometry on {}", mesh.name));
            }
            // Canonicalize signed zero. Other components are compared exactly.
            components[index * 3 + offset] = if value == 0.0 { 0 } else { value.to_bits() };
        }
    }
    Ok(Geometry {
        mesh: mesh_id,
        components,
    })
}

#[derive(Default)]
struct Audit {
    visible: usize,
    with_texture: usize,
    layered: usize,
    pairs: usize,
    messages: Vec<String>,
}

fn inspect(dom: &WeakDom, root: Ref) -> Result<Audit, String> {
    let mut result = Audit::default();
    let mut previous: HashMap<Geometry, Vec<Ref>> = HashMap::new();
    for mesh in dom.descendants_of(root) {
        if mesh.class.as_str() != "MeshPart" || !visible(mesh)? {
            continue;
        }
        result.visible += 1;
        let colors = color_sources(dom, mesh)?;
        if !colors.is_empty() {
            result.with_texture += 1;
        }
        if colors.len() > 1 {
            result.layered += 1;
            result.messages.push(format!(
                "COLOR  {}  {}",
                instance_path(dom, mesh.referent()),
                colors.join(" + ")
            ));
        }
        let others = previous.entry(geometry(mesh)?).or_default();
        result.pairs += others.len();
        for &same in others.iter() {
            result.messages.push(format!(
                "DUPLICATE  {}  {}",
                instance_path(dom, same),
                instance_path(dom, mesh.referent())
            ));
        }
        others.push(mesh.referent());
    }
    Ok(result)
}

fn run() -> Result<bool, Box<dyn std::error::Error>> {
    let args: Vec<_> = env::args_os().skip(1).collect();
    if args.len() != 1 {
        return Err("Expected one binary .rbxl file".into());
    }
    let path = PathBuf::from(&args[0]);
    let dom = rbx_binary::from_reader(BufReader::new(File::open(&path)?))?;
    let mut ok = true;
    for (service, folder) in [("Workspace", "City"), ("ServerStorage", "Interiors")] {
        let root = child(&dom, child(&dom, dom.root_ref(), service)?, folder)?;
        let result = inspect(&dom, root)?;
        println!("{service}.{folder}: visible MeshPart={}, with a color source={}, multiple color sources={}, exact duplicate pairs={}",
            result.visible,result.with_texture,result.layered,result.pairs);
        for message in result.messages {
            println!("{message}");
        }
        ok &= result.visible > 0 && result.layered == 0 && result.pairs == 0;
    }
    Ok(ok)
}

fn main() -> ExitCode {
    match run() {
        Ok(true) => ExitCode::SUCCESS,
        Ok(false) => ExitCode::FAILURE,
        Err(error) => {
            eprintln!("Cannot audit the saved place: {error}");
            ExitCode::from(2)
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use rbx_dom_weak::types::{CFrame, Content, Vector3};
    use rbx_dom_weak::InstanceBuilder;

    fn mesh(name: &str) -> InstanceBuilder {
        InstanceBuilder::new("MeshPart")
            .with_name(name)
            .with_property("Size", Vector3::new(4.0, 3.0, 2.0))
            .with_property("CFrame", CFrame::identity())
            .with_property("MeshContent", Content::from_uri("rbxassetid://1"))
    }

    #[test]
    fn decoded_place_reports_surface_and_decal_layers_and_coincident_meshes() {
        let surface = InstanceBuilder::new("SurfaceAppearance")
            .with_property("ColorMapContent", Content::from_uri("rbxassetid://2"));
        let decal = InstanceBuilder::new("Decal")
            .with_property("TextureContent", Content::from_uri("rbxassetid://3"));
        let clear_decal = InstanceBuilder::new("Texture")
            .with_property("Transparency", 1.0_f32)
            .with_property("TextureContent", Content::from_uri("rbxassetid://4"));
        let a = mesh("layered")
            .with_property("TextureContent", Content::from_uri("rbxassetid://5"))
            .with_child(surface)
            .with_child(decal);
        let b = mesh("single")
            .with_property("TextureContent", Content::from_uri("rbxassetid://5"))
            .with_child(clear_decal);
        let invisible = mesh("invisible").with_property("Transparency", 1.0_f32);
        let offset = mesh("neighbour").with_property("Size", Vector3::new(4.001, 3.0, 2.0));
        let source =
            WeakDom::new(InstanceBuilder::new("Folder").with_children([a, b, invisible, offset]));
        let mut bytes = Vec::new();
        rbx_binary::to_writer(&mut bytes, &source, &[source.root_ref()]).unwrap();
        let decoded = rbx_binary::from_reader(bytes.as_slice()).unwrap();
        let report = inspect(&decoded, decoded.root_ref()).unwrap();
        assert_eq!(report.visible, 3);
        assert_eq!(report.with_texture, 2);
        assert_eq!(report.layered, 1);
        assert_eq!(report.pairs, 1);
        let message = report
            .messages
            .iter()
            .find(|line| line.starts_with("COLOR"))
            .unwrap();
        assert!(
            message.contains("MeshPart ")
                && message.contains("SurfaceAppearance ")
                && message.contains("Decal ")
        );
    }
}
