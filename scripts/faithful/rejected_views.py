"""For sources excluded before conversion, compare the original with the retired delivery."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from sources import *
from mesh import align
from look import cameras, render

for row in scope():
    n=row['asset'];record=WORK/'records'/(n+'.json')
    if not record.exists():continue
    data=read(record);folder=WORK/'rejected'/n
    if not data.get('reason') or (folder/'previous-eye.png').exists():continue
    previous=ROOT/row['fbx'] if 'fbx' in row else LIB/'vehicles'/n/(n+'.fbx')
    if not previous.exists():continue
    try:
        obs,path=load(row);align(obs,row);folder.mkdir(parents=True,exist_ok=True)
        cams=cameras(obs);render(cams,folder,'original')
        bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.fbx(filepath=str(previous),use_image_search=False)
        for o in list(bpy.context.scene.objects):
            if o.name.startswith('COL_'):bpy.data.objects.remove(o,do_unlink=True)
        render(cams,folder,'previous')
        print('REFERENCE',n,flush=True)
    except Exception as exc:print('REFERENCE_ERROR',n,str(exc),flush=True)
