# pip install lunar_python==1.5.0
from lunar_python import Solar
import json
terms = {}
for year in range(1899,2052):
    table = Solar.fromYmd(year,6,1).getLunar().getJieQiTable()
    for name,date in table.items():
        if not name.isascii():
            terms[date.toYmd()] = name
for year in range(1900,2050):
    assert sum(k.startswith(str(year)) for k in terms)==24
with open("App/terms.json","w") as out:
    json.dump(terms,out,ensure_ascii=False,indent=2,sort_keys=True)
