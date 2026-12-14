"""Small original interior prints and flat-woven rugs, drawn on one native surface."""
from math import hypot, atan2, degrees


def draw(panel, add, prop, room, design, width, height, floor=False):
    surf,sp=add(panel,'SurfaceGui','WovenPattern' if floor else 'Inlay')
    prop(sp,'token','Face',1 if floor else 2)
    prop(sp,'token','SizingMode',0)
    prop(sp,'Vector2','CanvasSize',dict(X=640,Y=round(640*height/width)))
    prop(sp,'float','LightInfluence',1)
    def color(hexcode):
        return dict(zip('RGB',(v/255 for v in bytes.fromhex(hexcode))))
    def box(parent,name,x,y,w,h,tint,rotation=0,roundness=False):
        obj,pp=add(parent,'Frame',name)
        prop(pp,'UDim2','Size',dict(XS=w,XO=0,YS=h,YO=0))
        prop(pp,'Vector2','AnchorPoint',dict(X=.5,Y=.5))
        prop(pp,'UDim2','Position',dict(XS=x,XO=0,YS=y,YO=0))
        prop(pp,'Color3','BackgroundColor3',color(tint))
        prop(pp,'int','BorderSizePixel',0)
        if rotation:prop(pp,'float','Rotation',rotation)
        if roundness:
            _,corner=add(obj,'UICorner','Round');prop(corner,'UDim','CornerRadius',dict(S=.5,O=0))
        return obj
    if floor:
        base,edge,stitch={'steppe':('985845','d3ae7c','553f3b'),'copper':('805c43','c89f79','785a52'),
            'reed':('7e9484','d1c7a7','52675d'),'doormat':('665b50','9a8673','665b50')}[design]
        box(surf,'Field',.5,.5,1,1,base)
        for x in (.038,.962):box(surf,'Binding',x,.5,.024,.95,edge)
        for y in (.07,.93):box(surf,'Binding',.5,y,.94,.035,edge)
        if design=='doormat':
            for i in range(5):box(surf,'Rib',.5,.20+i*.15,.78,.018,edge)
        else:
            for j in range(3):
                x=.25+.25*j
                for k in range(3):
                    size=.091-.025*k
                    box(surf,'WovenDiamond',x,.5,size,size*width/height,(edge,stitch,base)[k],45)
        return
    frame=box(surf,'PaperMat',.5,.5,.959,.936,'dbd2b9')
    paper=box(frame,'Print',.5,.5,.916,.864,'bacbcc' if design in ('river','meadow') else 'c5bca7')
    if design in ('river','meadow','arches'):
        if design=='arches':
            box(paper,'Terracotta',.50,.50,1,1,'d0a77f')
            for i,c in enumerate(('8c6254','ad775d','e3c499')):
                box(paper,'Arch',.25+i*.235,.50,.24,.76,c,roundness=True)
                box(paper,'Foot',.25+i*.235,.70,.24,.36,c)
            return
        box(paper,'Sun',.72,.28,.10,.10*width/height,'e2c087',roundness=True)
        box(paper,'DistantHills',.5,.62,1,.24,'9baaa1')
        for x,y,w,h in ((.23,.58,.40,.18),(.63,.55,.70,.20)):
            box(paper,'Hill',x,y,w,h,'a7ada0',roundness=True)
        box(paper,'Field',.5,.83,1,.34,'809a98' if design=='river' else 'a2a16f')
        box(paper,'FarBank',.50,.69,1,.047,'718475')
        if design=='river':
            for i in range(5):box(paper,'Wake',.14+.16*i,.79+.055*(i%3),.10,.015,'c3d0bf')
            box(paper,'Tree',.17,.56,.06,.21,'617a66',roundness=True)
        else:
            for x,y in ((.18,.72),(.16,.78),(.24,.74),(.77,.85),(.72,.80)):
                box(paper,'Reed',x,y,.011,.15,'757d5f',-12)
    else:
        box(paper,'Sheet',.50,.50,1,1,'d7d5bc' if design=='network' else 'a4b7b6')
        def stroke(a,b,c,thickness):
            x,y=a;dx=(b[0]-x)*width;dy=(b[1]-y)*height
            box(paper,'Line',(x+b[0])/2,(y+b[1])/2,hypot(dx,dy)/width,thickness,c,degrees(atan2(dy,dx)))
        if design in ('network','junction'):
            paths=[((.08,.71),(.32,.46),(.55,.46),(.64,.25),(.92,.25)),
                   ((.11,.25),(.32,.46),(.47,.72),(.81,.72))]
            for path,c in zip(paths,('657e89','b17c60')):
                for a,b in zip(path,path[1:]):stroke(a,b,c,.047)
                for x,y in path[1:-1]:box(paper,'Stop',x,y,.033,.033*width/height,'f2e7c5',roundness=True)
        else:
            for i in range(3):
                box(paper,'Section',.25+i*.24,.48,.15,.15*width/height,'617e86',roundness=True)
                box(paper,'Bore',.25+i*.24,.48,.094,.094*width/height,'c7d5cf',roundness=True)
            for y in (.23,.74):stroke((.10,y),(.90,y),'5e7e80',.018)
