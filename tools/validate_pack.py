#!/usr/bin/env python3
"""Bounded, streaming OpenJ pack validation and transactional local installation."""
import argparse, contextlib, json, os, pathlib, shutil, stat, sys, tempfile, uuid, zipfile
MAX_FILE=2_000_000
MAX_TOTAL=512_000_000
MAX_FILES=30_002
class Invalid(ValueError): pass

def safe_name(name):
    p=pathlib.PurePosixPath(name)
    if not name or p.is_absolute() or '..' in p.parts or '\\' in name or ':' in name or '\x00' in name:
        raise Invalid(f'unsafe path: {name!r}')
    if not (name.endswith('.json') or name=='LICENSE.txt' or name.endswith('/')):
        raise Invalid(f'unexpected file type: {name}')
    return p

def parse(raw, path):
    try: return json.loads(raw.decode('utf-8'), object_pairs_hook=unique_object)
    except (UnicodeError,ValueError) as e: raise Invalid(f'{path}: {e}') from e

def unique_object(pairs):
    d={}
    for k,v in pairs:
        if k in d: raise Invalid(f'duplicate JSON property: {k}')
        d[k]=v
    return d

def text(obj,key,path):
    if not isinstance(obj,dict) or not isinstance(obj.get(key),str) or not obj[key].strip() or len(obj[key])>4000:
        raise Invalid(f'{path}/{key}: nonempty string <=4000 required')

def validate_episode(e,path='episode'):
    text(e,'id',path)
    if not isinstance(e.get('rounds'),list) or len(e['rounds'])!=2: raise Invalid(f'{path}/rounds: exactly two required')
    ids=set(); standard=True; clues=0
    def unique(obj,p):
        text(obj,'id',p)
        if obj['id'] in ids: raise Invalid(f'{p}/id: duplicate {obj["id"]}')
        ids.add(obj['id'])
    for ri,r in enumerate(e['rounds']):
        rp=f'{path}/rounds/{ri}'; unique(r,rp)
        cats=r.get('categories')
        if not isinstance(cats,list) or not 1<=len(cats)<=6: raise Invalid(f'{rp}/categories: 1–6 required')
        standard &= len(cats)==6
        doubles=0
        for ci,c in enumerate(cats):
            cp=f'{rp}/categories/{ci}'; unique(c,cp); text(c,'name',cp)
            qs=c.get('clues')
            if not isinstance(qs,list) or not 1<=len(qs)<=5: raise Invalid(f'{cp}/clues: 1–5 required')
            standard &= len(qs)==5
            for qi,q in enumerate(qs):
                qp=f'{cp}/clues/{qi}'; unique(q,qp)
                for k in ['clue','canonical_answer']: text(q,k,qp)
                if type(q.get('value')) is not int or not 1<=q['value']<=100000: raise Invalid(f'{qp}/value: positive integer <=100000 required')
                for k in ['accepted_variants','required_terms','forbidden_terms']:
                    if not isinstance(q.get(k,[]),list) or any(not isinstance(v,str) or len(v)>4000 for v in q.get(k,[])): raise Invalid(f'{qp}/{k}: string array required')
                if 'regex' in q: raise Invalid(f'{qp}/regex: unsupported; use explicit aliases')
                if type(q.get('daily_double',False)) is not bool: raise Invalid(f'{qp}/daily_double: boolean required')
                doubles += q.get('daily_double',False); clues+=1
        if doubles>ri+1: raise Invalid(f'{rp}: too many Daily Doubles')
    f=e.get('final',{})
    for k in ['category','clue','canonical_answer']: text(f,k,path+'/final')
    return {'id':e['id'],'title':e.get('title',e['id']),'clues':clues+1,'standard':standard}

class Pack:
    def __init__(self,path):
        self.path=pathlib.Path(path); self.zip=None
    def __enter__(self):
        if self.path.is_file() and self.path.suffix in ('.zip','.openjpack'):
            self.zip=zipfile.ZipFile(self.path)
            names=set(); total=0
            infos=self.zip.infolist()
            if len(infos)>MAX_FILES: raise Invalid('too many archive members')
            for i in infos:
                safe_name(i.filename)
                if i.filename in names: raise Invalid('duplicate archive member')
                names.add(i.filename)
                if stat.S_ISLNK(i.external_attr>>16) or i.flag_bits&1: raise Invalid('links/encryption forbidden')
                if i.file_size>MAX_FILE or (i.file_size>100000 and i.file_size>max(1,i.compress_size)*200): raise Invalid('oversized or excessive compression ratio')
                total+=i.file_size
            if total>MAX_TOTAL: raise Invalid('unpacked collection exceeds 512 MB')
        elif self.path.is_file(): self.path=self.path.parent
        if not self.zip and not self.path.is_dir(): raise Invalid('pack folder, manifest, or ZIP required')
        return self
    def read(self,name):
        safe_name(name)
        if self.zip:
            with self.zip.open(name) as f: raw=f.read(MAX_FILE+1)
        else:
            p=(self.path/name).resolve()
            if not p.is_relative_to(self.path.resolve()): raise Invalid('path escapes folder')
            with p.open('rb') as f: raw=f.read(MAX_FILE+1)
        if len(raw)>MAX_FILE: raise Invalid(f'{name}: exceeds member limit')
        return raw
    def manifest(self):
        m=parse(self.read('manifest.json'),'manifest.json')
        if not isinstance(m,dict) or m.get('schema_version')!='1.0': raise Invalid('unsupported schema_version')
        for k in ['id','title','author']: text(m,k,'manifest')
        eps=m.get('episodes')
        if not isinstance(eps,list) or not 1<=len(eps)<=20000 or any(not isinstance(n,str) for n in eps): raise Invalid('episodes must list 1–20000 paths')
        if len(set(eps))!=len(eps): raise Invalid('duplicate episode paths')
        for n in eps: safe_name(n)
        return m
    def __exit__(self,*args):
        if self.zip: self.zip.close()

def validate(path,install=None):
    stage=None
    try:
        with Pack(path) as pack:
            m=pack.manifest(); seen=set(); count=0; total=0; custom=0
            if install:
                root=pathlib.Path(install); (root/'collections').mkdir(parents=True,exist_ok=True)
                stage=pathlib.Path(tempfile.mkdtemp(prefix='.import-',dir=root/'collections'))
                index_file=(stage/'episode-index.jsonl').open('w',encoding='utf-8')
            else: index_file=contextlib.nullcontext()
            with index_file as index:
                for name in m['episodes']:
                    raw=pack.read(name); total+=len(raw)
                    if total>MAX_TOTAL: raise Invalid('collection exceeds 512 MB')
                    record=validate_episode(parse(raw,name),name)
                    if record['id'] in seen: raise Invalid(f'{name}: duplicate episode ID')
                    seen.add(record['id']); count+=record['clues']; custom+=not record['standard']
                    if stage:
                        p=stage/name; p.parent.mkdir(parents=True,exist_ok=True); p.write_bytes(raw)
                        index.write(json.dumps(dict(record,path=name))+'\n')
            if stage:
                (stage/'manifest.json').write_text(json.dumps(m),encoding='utf-8')
                dest=stage.parent/uuid.uuid4().hex
                stage.rename(dest); stage=dest
                idx=root/'collections.json'
                existing=json.loads(idx.read_text()) if idx.exists() else []
                existing.append(dict(m,path=str(dest.resolve()),enabled=True))
                tmp=idx.with_suffix('.json.tmp'); tmp.write_text(json.dumps(existing),encoding='utf-8'); os.replace(tmp,idx)
                stage=None
            return {'episodes':len(m['episodes']),'clues':count,'custom_episodes':custom,'episode_bytes':total,'installed':bool(install)}
    finally:
        if stage: shutil.rmtree(stage)

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('pack');p.add_argument('--install',metavar='OPENJ_DATA_DIR');a=p.parse_args()
    try: print(json.dumps(validate(a.pack,a.install),indent=2))
    except (Invalid,OSError,ValueError,KeyError,zipfile.BadZipFile) as e: print(f'INVALID: {e}',file=sys.stderr); return 1
    except KeyboardInterrupt: print('Import cancelled; staging removed.',file=sys.stderr); return 130
    return 0
if __name__=='__main__': sys.exit(main())
