"""Assemble repeatable daylight A/B sheets and the flat release from inspected candidates."""
import hashlib
import json
import shutil
import os
import ctypes
from budgets import BASELINE,CLOSED,budget
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT=Path(__file__).resolve().parents[2]
WORK=ROOT/'.research/faithful'
DEST=ROOT/'assets/import_ready/40_faithful'
import sys
sys.path.insert(0,str(ROOT/'scripts/moderation'))
from gate import check_paths, staging, promote
PREV=ROOT/'docs/images/faithful'


def read(p):
    return json.loads(p.read_text())


def detail(path):
    im=Image.open(path).convert('L')
    a=np.array(im,dtype=float)
    residual=a-np.asarray(im.filter(ImageFilter.GaussianBlur(1.3)),dtype=float)
    return np.mean(abs(residual)),float(a.std())


def sheet(n,folder,previous=False):
    page=Image.new('RGB',(1280,906),'#f3f5f7');d=ImageDraw.Draw(page)
    font=ImageFont.truetype('/System/Library/Fonts/Helvetica.ttc',21)
    d.text((13,6),n+'    •    оригинал',fill='#18232b',font=font)
    d.text((655,6),'Предыдущий FBX · снят с отбора' if previous else 'Повторный импорт FBX',fill='#18232b',font=font)
    for x,stage in [(0,'original'),(640,'previous' if previous else 'result')]:
        for y,view in [(35,'wide'),(486,'eye')]:
            page.paste(Image.open(folder/(stage+'-'+view+'.png')).convert('RGB'),(x,y))
    d.text((13,457),'Фасад с уровня глаз 5,5 stud, расстояние 10 stud',fill='#18232b',font=font)
    path=PREV/(n+'.jpg');page.save(path,quality=90,subsampling=0)
    return path


def main():
    global DEST
    delivery=DEST
    DEST=staging(delivery)
    PREV.mkdir(parents=True,exist_ok=True);DEST.mkdir(parents=True,exist_ok=True)
    catalog={r['asset']:r for r in read(ROOT/'assets/sources/_pipeline/preimport-qa/catalog.json')}
    decisions_file=Path(__file__).with_name('visual_decisions.json')
    decisions=read(decisions_file) if decisions_file.exists() else {}
    lines=[];accepted=[];rejected=[];files=set();measurements={}
    for record in sorted((WORK/'records').glob('*.json')):
        r=read(record);n=r['asset'];folder=WORK/'candidates'/n
        why=r.get('reason') or ' / '.join(r.get('issues',[]))
        visual=all((folder/(s+'-'+v+'.png')).exists() for v in ('wide','eye') for s in ('result','original'))
        preview=None
        specs=folder/(n+'.roblox-materials.json')
        if r.get('output') and specs.exists() and not r.get('reason'):
            r['textures']=len({v[k] for v in read(specs).values() for k in ('colorMap','normalMap','roughnessMap','metalnessMap') if k in v})
        if visual and not r.get("reason"):
            preview=sheet(n,folder)
            edges,stdev=detail(folder/'original-eye.png');after,actual=detail(folder/'result-eye.png')
            ratio=after/max(edges,.001)
            if not why and n!='In_Old_Mint' and edges>.48 and ratio<.78:why='Крупный план потерял мелкие детали (контраст границ %.0f%% от оригинала)'%(ratio*100)
        elif (WORK/'rejected'/n/'previous-eye.png').exists():
            preview=sheet(n,WORK/'rejected'/n,True)
        if n in decisions and not (r.get("tileMaterials") and n=="In_Big_Soviet_Panel_House_Lowpoly"):why=decisions[n] if not why else why+' / '+decisions[n]
        if not why and not visual:why='Отсутствует парный рендер'
        if not why:
            spec=read(folder/(n+'.roblox-materials.json'))
            maps={v[k] for v in spec.values() for k in ('colorMap','normalMap','roughnessMap','metalnessMap') if k in v}
            payload=[folder/(n+ext) for ext in ('.fbx','.roblox-materials.json','.collision.json')]+[folder/f for f in sorted(maps)]
            licence=next((p for p in [ROOT/'assets/import_ready'/catalog.get(n,{}).get('batch','vehicles_1')/(n+'.license.txt'), *list((ROOT/'assets/sources').glob('*/'+n+'/license.txt')), *list((ROOT/'assets/sources').glob('*/'+n+'/original/license.txt'))] if p.is_file()),None)
            if not licence:why='Нет подтверждённой лицензии'
            else:
                check_paths(payload)
                for p in payload:
                    assert p.exists();files.add(p.name)
                    target=DEST/p.name
                    temp=DEST/(p.name+'.link')
                    temp.unlink(missing_ok=True)
                    clone=getattr(ctypes.CDLL(None),'clonefile',None)
                    if clone is None or clone(os.fsencode(p),os.fsencode(temp),0)!=0:shutil.copyfile(p,temp)
                    os.replace(temp,target)
                files.add(n+'.license.txt');shutil.copyfile(licence,DEST/(n+'.license.txt'))
                r['textures']=len(maps)
        if why:rejected.append(n)
        else:
            accepted.append(n)
            measurements[n]={'sourceTriangles':r['original'],'triangles':r['output'],'parts':r['parts'],'textures':r['textures'],'largestPart':r['maxPart'],'budget':budget(n,catalog.get(n,{}).get('category','transport')),'yawDegrees':r.get('yaw',0)}
        linked='['+n+'](images/faithful/'+n+'.jpg)' if preview else n
        old=BASELINE[n]
        counts=[r.get('output','—'),r.get('parts','—'),r.get('textures','—')]
        if r.get('reason') and not r.get('maxPart'):counts[1:]=['—','—']
        lines.append('| '+' | '.join(map(str,[linked,r.get('original') or old[0],old[1],*counts,old[-1],'В поставке' if not why else why]))+' |')
    manifest=DEST/'manifest.json'
    previous=delivery/'manifest.json'
    retired=set(read(previous).get('files',[]))-files if previous.exists() else set()
    manifest.write_text(json.dumps({'assets':accepted,'measurements':measurements,'files':sorted(files),'ownerReview':rejected,'studioTested':False},ensure_ascii=False,indent=2)+'\n')
    promote(DEST,delivery,retired)
    promotions=[n for n in accepted if BASELINE[n][-1]!='В поставке']
    withdrawals=[n for n in rejected if BASELINE[n][-1]=='В поставке']
    large_parts=[(n,read(WORK/'records'/(n+'.json'))['parts']) for n in accepted if read(WORK/'records'/(n+'.json'))['parts']>30]
    report=ROOT/'docs/GOAL_9_PHASE_3.md'
    report.write_text(f"""# Goal 9 · Фасады, транспорт и декор с исходными UV

21.11.2026. В [40_faithful](../assets/import_ready/40_faithful/) передано {len(accepted)} моделей. Изначально 93 модели в поставке и 70 отклонённых. После решений владельца {len(rejected)} вне поставки, из них четыре окончательно отклонены. Каждая ссылка в таблице открывает общий вид и кадр с высоты 5,5 stud с расстояния 10 stud. Слева исходная геометрия, справа повторный импорт поставочного FBX в Blender при том же дневном свете. Studio — **НЕ ПРОВЕРЕНО**, игровую приёмку проводит Claude.

Из 70 прежних отказов возвращено {len(promotions)}. Из первой поставки отозвано {len(withdrawals)} после проверки новых классов и лимитов. Легковые машины ограничены 40 000, общественный транспорт 60 000, жильё 80 000, ключевые здания 120 000, мелкие предметы 5 000. Здания цеха, техническая электроподстанция и ангар отнесены к ключевым объектам, дорожные секции и мосты к крупным конструкциям. На каждую отдельную деталь действует лимит 10 000. Модели выше мягкого ориентира в 30 деталей: {', '.join(n+' ('+str(k)+')' for n,k in large_parts) or 'нет'}.

Взяты исходные glTF, GLB, авторские Blender-сцены и генераторы. Сохранены UV, включая повторение за границами квадрата. Крупный материал разделён пространственно по треугольникам. Для ранее отклонённых из-за уменьшения карт исходные пиксели нарезаны на тайлы до 1024. Пересекающие границы UV треугольники разделены с интерполяцией угловых нормалей. Для превышения бюджета применяется планарное растворение и взвешенное упрощение с приоритетом сохранения контура, материалов и UV. При нарезке карт количество деталей может превышать ориентир в 30. У пересобранных фасадов равномерный масштаб по высоте R15, коробки измерены по новой геометрии. На АЗС навесы и колонны измерены отдельно. Порог детали 10 000. Сравнение включает детализацию глазом и контраст мелких границ. В колонке «результат» для отклонённых может стоять измерение пробной сборки. Прочерк означает, что поставочный вариант не изготовлен.

JSON коробок содержит локальные stud Studio. Позиция вычисляется как (−x, z, y)/0,28, ориентация переводится сменой базиса, фасад +Z. FBX использует метры, общий scale при импорте 1/0,28 в режиме импорта метров проекта. Скрипт [apply_alpha](../tools/studio/apply_alpha.luau) работает в Edit. Выделите импортированную модель, выполните скрипт и выберите её файл материалов. Для alpha используется исходная RGBA-карта. Дополнительные карты PBR перечислены рядом. Лицензии лежат рядом с моделями. Для применения коробок выделите модель и запустите [скрипт коллизий](../tools/studio/apply_faithful_collisions.luau).

Способ изготовления сверен 21.11.2026 по авторским карточкам. Старую электроподстанцию автор описал как фотограмметрию по 82 снимкам. Для пятиэтажки с исходной картой 8K автор указал моделирование в Maya и текстурирование в Substance Painter. [Электроподстанция](https://sketchfab.com/3d-models/soviet-electrical-substation-old-687f2d25e1e24d1386b4cbd3f7986eb6) · [Пятиэтажка](https://sketchfab.com/3d-models/low-poly-soviet-apartment-building-8k-05229ac1d1f94e6c8cacaad91110c602)

У [решётки Old Mint](images/faithful/Old_Mint_alpha.png) исходная RGBA-карта 256×256 и прозрачные просветы. Совпадавшие поверхности двух полос кровли разведены на 1 мм. Численная разница контраста на входе учитывает тень под порталом. Для исключённых до сборки при наличии рендеров справа показана отдельно подписанная предыдущая редакция.

| Модель / сравнение | Оригинал, tri | Прежний FBX, tri | Новый FBX, tri | Детали | Карты | Было | Стало |
| --- | ---: | ---: | ---: | ---: | ---: | --- | --- |
"""+'\n'.join(lines)+'\n')
    print(len(accepted),'delivered;',len(rejected),'owner review')
if __name__=='__main__':main()
