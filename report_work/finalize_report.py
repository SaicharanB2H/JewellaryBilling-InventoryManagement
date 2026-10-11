from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
from lxml import etree
import json, re, hashlib
ROOT=Path(__file__).parent
OUT=ROOT.parent/'Industry Internship Report Sai Charan Chary.docx'
REF=Path(r'C:\Users\saich\Downloads\Summer Internship Report Template (3).docx')
NS={'w':'http://schemas.openxmlformats.org/wordprocessingml/2006/main'}
fields=json.loads((ROOT/'final_render_3/fields.json').read_text(encoding='utf-8-sig'))
values={re.search(r'PAGEREF\s+(\w+)',f['code']).group(1):f['result'] for f in fields if 'PAGEREF' in f['code']}
with ZipFile(OUT) as z: parts={n:z.read(n) for n in z.namelist()}
root=etree.fromstring(parts['word/document.xml'])
count=0
for p in root.xpath('.//w:p',namespaces=NS):
    instr=p.xpath('./w:r/w:instrText/text()',namespaces=NS)
    if instr and 'PAGEREF' in ''.join(instr):
        name=re.search(r'PAGEREF\s+(\w+)',''.join(instr)).group(1)
        texts=p.xpath('./w:r/w:t',namespaces=NS)
        assert len(texts)==1
        texts[0].text=values[name]
        count+=1
parts['word/document.xml']=etree.tostring(root,encoding='UTF-8',xml_declaration=True,standalone=True)
with ZipFile(OUT,'w',ZIP_DEFLATED) as z:
    for name,blob in parts.items(): z.writestr(name,blob)
with ZipFile(REF) as orig, ZipFile(OUT) as final:
    editable={'word/document.xml','word/settings.xml','word/_rels/document.xml.rels'}
    changed=[n for n in orig.namelist() if orig.read(n)!=final.read(n)]
    assert set(changed)<=editable
    orig_root=etree.fromstring(orig.read('word/document.xml'))
    assert len(root.xpath('.//w:sectPr',namespaces=NS))==2
    for old,new in zip(orig_root.xpath('.//w:sectPr',namespaces=NS),root.xpath('.//w:sectPr',namespaces=NS)):
        for prop in ['pgSz','pgMar']:
            assert dict(old.find('w:'+prop,NS).attrib)==dict(new.find('w:'+prop,NS).attrib)
    texts=' '.join(root.xpath('.//w:t/text()',namespaces=NS))
    for sample in ['<Name>','CHAPTER NAME','Table Caption','Figure Caption','INSERT THE CERTIFICATE','Give your acknowledgement','Listed by Alphabetical','00XYZ000','Title of the industry internship']:
        assert sample not in texts, sample
    assert 'Gudikandula Sai Charan Chary' in texts
    assert '23BAI1536' in texts
    assert 'Kamakshi GoldSmith Works Pvt Ltd' in texts
    assert all(v not in ('','Error! Bookmark not defined.') for v in values.values())
    report={'reference_sha256':hashlib.sha256(REF.read_bytes()).hexdigest(),'changed_parts':changed,'preserved_parts':[n for n in orig.namelist() if n not in changed],'refreshed_page_fields':count,'page_values':values,'document_bytes':OUT.stat().st_size}
    (ROOT/'final-audit.json').write_text(json.dumps(report,indent=2))
print('Page references cached:',count)
print('Preservation checks passed')
