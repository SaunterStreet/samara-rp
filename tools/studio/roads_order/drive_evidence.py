"""Summarize native player actions by shift GUID. Never combine two gigs to claim a route."""
import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
DEFAULT = ROOT / 'build/road_order'
LINES = ('Tram2', 'Tram1', 'Tram3', 'Tram4', 'Bus2', 'Trolley2', 'Minibus2')


def reports(directory, since):
    schedules=json.loads((ROOT/'tools/studio/roads_order/transit-network.json').read_text())['lines']
    shifts={}
    for path in sorted(directory.glob('shift-*-*.ndjson')):
        _,line,timestamp=path.stem.split('-')
        if int(timestamp)<since:
            continue
        current=None
        for source in path.read_text().splitlines():
            try:
                row=json.loads(source)
            except json.JSONDecodeError:
                continue
            current=row.get('task',current)
            if not current:
                continue
            key=(line,current)
            shift=shifts.setdefault(key,dict(line=line,task=current,stops=set(),paid=[],ended=False,initial=None,balance=None,
                count=len(schedules[line]['stops']),switch=False,first=int(timestamp),last=int(timestamp)))
            shift['last']=max(shift['last'],int(timestamp))
            if shift['initial'] is None and row.get('stage') in ('Drive','StopReady','Board') and 'balance' in row:
                shift['initial']=row['balance']
            if 'balance' in row:
                shift['balance']=row['balance']
            shift['switch'] |= bool(row.get('bell'))
            if row.get('stage')=='Board' and row.get('doors') is True or row.get('event')=='door-open' and row.get('doors') is True:
                shift['stops'].add(row['stop'])
            if row.get('end') is True:
                shift['paid']=row['serverPaidStops']
                shift['ended']=True
                shift['delta']=row['balance']-shift['initial'] if shift['initial'] is not None else 0
            if row.get('event')=='end' and row.get('payment_receipt') is True:
                shift['ended']=True
                shift['delta']=row.get('settlement_delta',row['delta'])
                shift['initial']=row.get('initial_balance',row['balance']-row['delta'])
                shift['rideBalanceDifference']=row['delta']
                shift['paid']=[current]
    result={}
    for line in LINES:
        records=[s for (l,_),s in shifts.items() if l==line]
        if not records:
            result[line]={'status':'не начато'}
            continue
        for r in records:
            r['stops']=sorted(r['stops'])
            r['verified']=r['ended'] and len(r['stops'])==r['count'] and bool(r['paid']) and r.get('delta',0)>0
        best=max(records,key=lambda r:(r['verified'],r['last']))
        result[line]={'status':'пройдено' if best['verified'] else 'частично',**best}
    return result


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--since',type=int,default=0,help='Earliest starting timestamp of accepted evidence')
    parser.add_argument('--directory',type=Path,default=DEFAULT)
    args=parser.parse_args()
    print(json.dumps(reports(args.directory,args.since),ensure_ascii=False,indent=2))
