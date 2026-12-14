"""Portable, single-material image maps, without a mesh bake or UV repack."""
import hashlib
import io
import json
import re
import struct
import sys
from pathlib import Path
from urllib.parse import unquote

import bpy
import numpy as np
from sources import ROOT, PIPE, WORK, read
sys.path.extend(str(p) for p in (WORK/'venv/lib').glob('python*/site-packages'))
from PIL import Image

PATCHES={str((ROOT/r['source']).resolve()):ROOT/r['replacement'] for r in read(PIPE/'incoming-2026-11-13/texture-patch-audit.json')}


def gltf_data(path):
    if path.suffix=='.gltf': return read(path), None
    if path.suffix!='.glb':return {},None
    with path.open('rb') as f:
        f.seek(12);size,_=struct.unpack('<II',f.read(8));doc=json.loads(f.read(size));f.read(8)
        return doc,f.tell()


def upstream(socket,seen=None):
    if not socket or not socket.is_linked:return None
    seen=set() if seen is None else seen
    node=socket.links[0].from_node
    if node in seen:return None
    seen.add(node)
    if node.type=='TEX_IMAGE' and node.image:return node.image
    for inp in node.inputs:
        result=upstream(inp,seen)
        if result:return result
    return None


class Library:
    def __init__(self,path,folder,name):
        self.path=path; self.folder=folder; self.name=name
        self.doc,self.bin=gltf_data(path)
        self.original={m.get('name',''):m for m in self.doc.get('materials',[])}
        self.native={};self.full_images={};self.uv={};self.transforms={};self.issues=[]

    def bytes(self,ref):
        src=self.doc['images'][self.doc['textures'][ref['index']]['source']]
        if self.name.endswith(('_Sand','_Sage')) and self.path.suffix=='.glb':
            image_id=self.doc['textures'][ref['index']]['source']
            variant=ROOT/'assets/sources/buildings'/self.name/'textures'/('Image_%d.png'%image_id)
            if variant.exists():return variant.read_bytes()
        if 'uri' in src:
            f=(self.path.parent/unquote(src['uri'])).resolve()
            return PATCHES.get(str(f),f).read_bytes()
        view=self.doc['bufferViews'][src['bufferView']]
        with self.path.open('rb') as f:
            f.seek(self.bin+view.get('byteOffset',0));return f.read(view['byteLength'])

    def map(self,data,role,factor,limit):
        im=Image.open(io.BytesIO(data)).convert('RGBA')
        if factor!=[1,1,1,1]:
            arr=np.asarray(im).copy()
            for i,f in enumerate(factor):
                if f!=1:
                    v=np.arange(256)/255
                    if i<3:
                        lin=np.where(v<=.04045,v/12.92,((v+.055)/1.055)**2.4)*f
                        v=np.where(lin<.0031308,12.92*lin,1.055*lin**(1/2.4)-.055)
                    else:v=v*f
                    arr[:,:,i]=np.rint(np.clip(v,0,1)*255).astype('uint8')[arr[:,:,i]]
            im=Image.fromarray(arr)
        native_size=im.size
        im.thumbnail((limit,limit),Image.Resampling.LANCZOS)
        token=hashlib.sha256(im.tobytes()+str(im.size).encode()).hexdigest()[:14]
        filename=f'{self.name}__{role}_{token}.png'
        dest=self.folder/filename
        if max(native_size)>limit:
            self.native[filename]=(data,role,factor,native_size)
        if not dest.exists():im.save(dest,compress_level=3)
        return filename

    def tile_grid(self,spec):
        sizes=[self.native[f][3] for f in spec.values() if isinstance(f,str) and f in self.native]
        return tuple((max(s[i] for s in sizes)+1023)//1024 for i in (0,1)) if sizes else (1,1)

    def tile_material(self,material,spec,key,grid):
        copy=material.copy();copy.name=material.name+'_T%d_%d'%key;out=dict(spec)
        for role in ('colorMap','normalMap','roughnessMap','metalnessMap'):
            filename=spec.get(role)
            if not filename:continue
            if filename not in self.full_images:
                if filename in self.native:
                    blob,_,factor,_=self.native[filename]
                    im=Image.open(io.BytesIO(blob))
                    if any(v!=1 for v in factor):
                        im=im.convert('RGBA');bands=[]
                        for k,band in enumerate(im.split()):
                            v=np.arange(256)/255;f=factor[k]
                            lin=np.where(v<=.04045,v/12.92,((v+.055)/1.055)**2.4)*f
                            tint=np.where(lin<.0031308,12.92*lin,1.055*lin**(1/2.4)-.055) if k<3 else v*f
                            bands.append(band.point(np.rint(np.clip(tint,0,1)*255).astype('uint8').tolist()))
                        im=Image.merge('RGBA',bands)
                else:im=Image.open(self.folder/filename)
                self.full_images[filename]=im
            im=self.full_images[filename];u,v=key;nx,ny=grid;w,h=im.size
            box=(round(w*u/nx),round(h*(ny-1-v)/ny),round(w*(u+1)/nx),round(h*(ny-v)/ny))
            tile=im.crop(box);assert max(tile.size)<=1024 and min(tile.size)>0
            token=hashlib.sha256(tile.tobytes()+str((tile.size,tile.mode)).encode()).hexdigest()[:14]
            dest=f'{self.name}__{role}_{token}.png';path=self.folder/dest
            if not path.exists():tile.save(path,compress_level=5)
            for node in copy.node_tree.nodes:
                if node.type=='TEX_IMAGE' and node.image and Path(bpy.path.abspath(node.image.filepath)).name==filename:
                    source_space=node.image.colorspace_settings.name
                    node.image=bpy.data.images.load(str(path),check_existing=True);node.image.colorspace_settings.name=source_space
            out[role]=dest
        out['tile']=list(key);out['grid']=list(grid)
        return copy,out

    def material(self,m,index):
        name=m.name if m else 'Default'
        info=self.original.get(name) or self.original.get(re.sub(r'\.\d{3}$','',name)) or {}
        pbr=info.get('pbrMetallicRoughness',{})
        shader=m.node_tree.nodes.get('Principled BSDF') if m and m.node_tree else None
        legacy=info.get('extensions',{}).get('KHR_materials_pbrSpecularGlossiness',{})
        factor=pbr.get('baseColorFactor',legacy.get('diffuseFactor',[1,1,1,1]))
        alpha=info.get('alphaMode','OPAQUE')!='OPAQUE'
        spec={'source_material':name,'alpha':alpha,'doubleSided':info.get('doubleSided',True)}
        texture=pbr.get('baseColorTexture') or legacy.get('diffuseTexture')
        content=None
        if texture:
            content=self.bytes(texture)
            self.uv[m]='UVMap' if not texture.get('texCoord') else 'UVMap.%03d'%texture['texCoord']
            transform=texture.get('extensions',{}).get('KHR_texture_transform')
            if transform:
                self.transforms[m]=transform
                if 'texCoord' in transform:
                    self.uv[m]='UVMap' if not transform['texCoord'] else 'UVMap.%03d'%transform['texCoord']
        elif not info:
            image=upstream(shader.inputs['Base Color']) if shader else None
            if image:
                if image.packed_file:content=bytes(image.packed_file.data)
                else:content=Path(bpy.path.abspath(image.filepath)).read_bytes()
            elif shader:factor=list(shader.inputs['Base Color'].default_value)
            if shader:
                a=shader.inputs['Alpha'];factor[3]=a.default_value;alpha=a.is_linked or factor[3]<.999
        spec['alpha']=alpha
        if not alpha:factor[3]=1
        dest=bpy.data.materials.new('F_%02d'%index);dest.use_nodes=True
        bs=dest.node_tree.nodes.get('Principled BSDF')
        def image_node(key,filename):
            node=dest.node_tree.nodes.new('ShaderNodeTexImage')
            node.image=bpy.data.images.load(str(self.folder/filename),check_existing=True)
            node.extension='REPEAT';spec[key]=filename
            return node
        if content:
            filename=self.map(content,'color',factor,1024)
            node=image_node('colorMap',filename)
            dest.node_tree.links.new(node.outputs['Color'],bs.inputs['Base Color'])
            if alpha:dest.node_tree.links.new(node.outputs['Alpha'],bs.inputs['Alpha'])
        else:
            bs.inputs['Base Color'].default_value=factor;bs.inputs['Alpha'].default_value=factor[3]
        spec['color']=([255,255,255] if content else [round(255*(12.92*x if x<=.0031308 else 1.055*x**(1/2.4)-.055)) for x in factor[:3]])
        spec['transparency']=0 if content else 1-factor[3]
        bs.inputs['Roughness'].default_value=pbr.get('roughnessFactor',shader.inputs['Roughness'].default_value if shader else .75)
        bs.inputs['Metallic'].default_value=pbr.get('metallicFactor',shader.inputs['Metallic'].default_value if shader else 0)
        orm=pbr.get('metallicRoughnessTexture')
        if orm:
            im=Image.open(io.BytesIO(self.bytes(orm))).convert('RGB')
            for channel,key,prop,mult in [(1,'roughnessMap','Roughness',pbr.get('roughnessFactor',1)),(2,'metalnessMap','Metallic',pbr.get('metallicFactor',1))]:
                band=im.getchannel(channel).point(lambda x:round(x*mult))
                if band.getextrema()[0]==band.getextrema()[1]:
                    bs.inputs[prop].default_value=band.getextrema()[0]/255
                    continue
                out=io.BytesIO();band.save(out,format='PNG')
                fn=self.map(out.getvalue(),key,[1]*4,1024);node=image_node(key,fn);node.image.colorspace_settings.name='Non-Color'
                dest.node_tree.links.new(node.outputs['Color'],bs.inputs[prop])
        if info.get('normalTexture'):
            ref=info['normalTexture'];fn=self.map(self.bytes(ref),'normal',[1]*4,1024)
            n=image_node('normalMap',fn);n.image.colorspace_settings.name='Non-Color'
            normal=dest.node_tree.nodes.new('ShaderNodeNormalMap');normal.inputs['Strength'].default_value=ref.get('scale',1)
            dest.node_tree.links.new(n.outputs['Color'],normal.inputs['Color']);dest.node_tree.links.new(normal.outputs['Normal'],bs.inputs['Normal'])
        return dest,spec
