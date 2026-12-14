#!/usr/bin/env python3
"""Extract audited static templates one free donor at a time, via official MCP."""
import argparse
import base64
import json
import time
from pathlib import Path
from studio_mcp import StudioMCP

ROOT = Path(__file__).resolve().parents[1]
SOURCES = ['13168370735', '12172647912', '655656631', '11729858187',
           '10847897579', '15472204631', '12408068940']


def decode(result):
    text = '\n'.join(x['text'] for x in result['content'] if x['type'] == 'text')
    try:
        return json.loads(text)
    except ValueError:
        return text


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--studio-id', required=True)
    args = parser.parse_args()
    catalog = json.loads((ROOT / 'assets/city-v2/cluster-art-sources.json').read_text())
    metadata = {x['id']: x for x in catalog['candidates']}
    cleaner = (ROOT / 'scripts/prepare_city_v2_candidates.luau').read_text()
    extractor = (ROOT / 'scripts/prepare_cluster_art.luau').read_text()
    with StudioMCP() as client:
        def run(code):
            for attempt in range(4):
                try:
                    return decode(client.call('execute_luau', dict(
                        studio_id=args.studio_id, datamodel_type='Edit', code=code)))
                except (RuntimeError, TimeoutError):
                    if attempt == 3:
                        raise
                    time.sleep(2)
        run("assert(game.GameId==0 and not game.RunService:IsRunning(),'Edit only');"
            "local f=game.ServerStorage:FindFirstChild('ClusterCandidates');if not f then "
            "f=Instance.new('Folder');f.Name='ClusterCandidates';f.Parent=game.ServerStorage end;return true")
        for asset in SOURCES:
            assert metadata[asset]['metadata']['fiatProduct']['isFree'], asset
            exists = run(f"return game.ServerStorage.ClusterCandidates:FindFirstChild('C_{asset}')~=nil")
            if not exists:
                client.call('insert_asset', dict(studio_id=args.studio_id, assetId=asset,
                    assetName='C_' + asset, assetType='Model',
                    parentPath='game.ServerStorage.ClusterCandidates'))
            code = ("_G.ClusterExtractionAudits=_G.ClusterExtractionAudits or {};"
                    f"if _G.ClusterExtractionAudits['{asset}']then return _G.ClusterExtractionAudits['{asset}']end;"
                    f"local f=game.ServerStorage.ClusterCandidates;local root=f.C_{asset};"
                    f"if not root:IsA('Model')then root.Name='Contents';local n=Instance.new('Model');"
                    f"n.Name='C_{asset}';root.Parent=n;n.Parent=f;root=n end;"
                    "local clean=Instance.new('ModuleScript');clean.Source=" + json.dumps(cleaner) +
                    ";clean.Parent=game.ServerStorage;local prep=Instance.new('ModuleScript');prep.Source=" +
                    json.dumps(extractor) + ";prep.Parent=game.ServerStorage;"
                    "local audit=require(clean)(root);require(prep).build();clean:Destroy();prep:Destroy();"
                    f"_G.ClusterExtractionAudits['{asset}']=audit;return audit")
            audit = run(code)
            print(f'Extracted {asset}: {audit}', flush=True)
            metadata[asset]['extractionAudit'] = audit
            catalog['selectedAssetIds'] = SOURCES
            (ROOT / 'assets/city-v2/cluster-art-sources.json').write_text(
                json.dumps(catalog, ensure_ascii=False, indent=2) + '\n')
            info = run("local f=game.ServerStorage.ClusterArtTemplates;"
                       "_G.ArtExport=buffer.tostring(game.EncodingService:Base64Encode("
                       "game.SerializationService:SerializeInstancesAsync({f})));return{length=#_G.ArtExport}")
            with (ROOT / 'assets/city-v2/cluster-art-templates.rbxm').open('wb') as output:
                for start in range(0, info['length'], 48000):
                    output.write(base64.b64decode(run(
                        f"return _G.ArtExport:sub({start+1},{start+48000})")))
            info = run("local out={};for _,m in game.ServerStorage.ClusterArtTemplates:GetChildren()do "
                       "local cf,s=m:GetBoundingBox();out[m.Name]={size={s.X,s.Y,s.Z},"
                       "center={cf.X,cf.Y,cf.Z},parts=#m:GetChildren(),doorX=m:GetAttribute('DoorX'),"
                       "assetId=m:GetAttribute('SourceAssetId')};end;return game.HttpService:JSONEncode(out)")
            (ROOT / 'assets/city-v2/cluster-art-templates.json').write_text(
                json.dumps(info, ensure_ascii=False, indent=2) + '\n')
            print(f'Saved {len(info)} templates', flush=True)
            run(f"local m=game.ServerStorage.ClusterCandidates:FindFirstChild('C_{asset}');if m then m:Destroy()end;return true")


if __name__ == '__main__':
    main()
