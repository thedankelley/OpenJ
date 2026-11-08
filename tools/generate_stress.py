#!/usr/bin/env python3
"""Generate original synthetic episodes, one file at a time."""
import argparse,json,pathlib
p=argparse.ArgumentParser();p.add_argument('output',type=pathlib.Path);p.add_argument('--episodes',type=int,default=100);a=p.parse_args()
if not 1<=a.episodes<=20000: p.error('episodes must be 1–20000')
a.output.mkdir(parents=True,exist_ok=False);(a.output/'episodes').mkdir()
names=[]
for i in range(a.episodes):
    e={'id':f'synthetic-{i}','title':f'Synthetic {i}','rounds':[],'final':{'category':'INVENTED NUMBERS','clue':f'The identifier assigned to synthetic episode {i}.','canonical_answer':str(i)}}
    for r in range(2):
        cats=[]
        for c in range(6):
            qs=[{'id':f'r{r}c{c}q{q}','value':200*(r+1)*(q+1),'clue':f'In this invented exercise, add {i+c} and {q}.','canonical_answer':str(i+c+q)} for q in range(5)]
            cats.append({'id':f'r{r}c{c}','name':f'ARITHMETIC {c+1}','clues':qs})
        e['rounds'].append({'id':f'round{r}','type':'standard','categories':cats})
    name=f'episodes/{i:05}.json';names.append(name);(a.output/name).write_text(json.dumps(e),encoding='utf-8')
(a.output/'manifest.json').write_text(json.dumps({'schema_version':'1.0','id':'org.openj.synthetic','title':f'Synthetic {a.episodes}','author':'OpenJ generator','license':'CC0-1.0','episodes':names}),encoding='utf-8')
print(f'Generated {a.episodes} invented episodes')
