#!/usr/bin/env python3
"""Transform a user-supplied JSONL export. No network requests or scraping.
Each row: {id,title,airdate,episode_number,rounds:[{categories:[{name,clues:
[{clue,response,value,daily_double}]}]}],final:{category,clue,response}}.
Incomplete records are logged and skipped; never infer missing metadata.
"""
import argparse,json,pathlib,sys
from validate_pack import validate_episode,Invalid
p=argparse.ArgumentParser(description=__doc__);p.add_argument('input',type=pathlib.Path);p.add_argument('output',type=pathlib.Path);p.add_argument('--rights-confirmed',action='store_true');a=p.parse_args()
if not a.rights_confirmed: p.error('Confirm permission to use your local dataset with --rights-confirmed')
a.output.mkdir(parents=True,exist_ok=False);(a.output/'episodes').mkdir();names=[];seen=set()
with a.input.open(encoding='utf-8') as src,(a.output/'import-report.txt').open('w') as log:
    for line_no,line in enumerate(src,1):
        try:
            e=json.loads(line)
            if e['id'] in seen: raise Invalid('duplicate episode id')
            for ri,r in enumerate(e['rounds']):
                r.setdefault('id',f'round-{ri}');r.setdefault('type','standard')
                for ci,c in enumerate(r['categories']):
                    c.setdefault('id',f'r{ri}c{ci}')
                    for qi,q in enumerate(c['clues']):
                        q.setdefault('id',f'r{ri}c{ci}q{qi}')
                        if 'canonical_answer' not in q:q['canonical_answer']=q.pop('response')
            if 'canonical_answer' not in e['final']:e['final']['canonical_answer']=e['final'].pop('response')
            e['provenance']={'local_file':a.input.name,'line':line_no,'source':'User-provided J-Archive-derived export','rights_confirmed_by_user':True}
            validate_episode(e)
            seen.add(e['id']);name=f'episodes/{line_no:06}.json';names.append(name);(a.output/name).write_text(json.dumps(e,ensure_ascii=False),encoding='utf-8')
        except (ValueError,KeyError,TypeError) as err:log.write(f'Line {line_no}: {err}\n')
(a.output/'manifest.json').write_text(json.dumps({'schema_version':'1.0','id':'local.jarchive-import','title':'User-provided historical collection','author':'Original source / user import','source_url':'https://j-archive.com','license':'Unspecified; user responsible for permission','episodes':names}),encoding='utf-8')
print(f'Converted {len(names)} episodes; inspect import-report.txt. No content retrieved online.')
