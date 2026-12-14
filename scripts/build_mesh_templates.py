#!/usr/bin/env python3
"""Generate ordinary MeshPart templates for Rojo; no editable geometry or uploads."""
import json
from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parent.parent
METRES_PER_STUD = 0.28


def prop(item, tag, name, text=None):
    properties = item.find('Properties')
    if properties is None:
        properties = ET.SubElement(item, 'Properties')
    value = ET.SubElement(properties, tag, name=name)
    value.text = text
    return value


def main():
    data = json.loads((ROOT / 'assets/asset-ids.json').read_text())
    root = ET.Element('roblox', version='4')
    folder = ET.SubElement(root, 'Item', {'class': 'Folder', 'referent': 'Templates'})
    prop(folder, 'string', 'Name', 'UploadedMeshTemplates')
    count = 0
    for name, asset in sorted(data['Assets'].items()):
        model = ET.SubElement(folder, 'Item', {'class': 'Folder', 'referent': name})
        prop(model, 'string', 'Name', name)
        for row in asset['Parts']:
            assert row['MeshId'] and row['TextureId'], row['Name']
            part = ET.SubElement(model, 'Item', {'class': 'MeshPart', 'referent': row['Name']})
            prop(part, 'string', 'Name', row['Name'])
            for key, source in [('MeshId', 'MeshId'), ('TextureID', 'TextureId')]:
                ET.SubElement(prop(part, 'Content', key), 'url').text = row[source]
            for key, value in [('Anchored', 'true'), ('CanCollide', 'false'),
                               ('CanTouch', 'false'), ('CanQuery', 'false')]:
                prop(part, 'bool', key, value)
            size = prop(part, 'Vector3', 'size')
            initial = prop(part, 'Vector3', 'InitialSize')
            for axis, value in zip('XYZ', row['Size']):
                ET.SubElement(size, axis).text = str(value)
                ET.SubElement(initial, axis).text = str(value * METRES_PER_STUD)
            count += 1
    ET.indent(root)
    ET.ElementTree(root).write(ROOT / 'assets/uploaded-mesh-templates.rbxmx',
                               encoding='utf-8', xml_declaration=True)
    print('Ordinary MeshPart templates:', count)


if __name__ == '__main__':
    main()
