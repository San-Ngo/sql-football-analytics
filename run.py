"""Load the 3 CSVs into an in-memory SQLite DB and run every query in queries.sql."""
import sqlite3, csv, pathlib, re
here = pathlib.Path(__file__).parent
db = sqlite3.connect(":memory:")
def load(name, table, cols):
    rows = list(csv.DictReader(open(here/"data"/name)))
    db.execute(f"CREATE TABLE {table} ({', '.join(cols)})")
    keys = list(rows[0].keys())
    db.executemany(f"INSERT INTO {table} VALUES ({','.join('?'*len(keys))})",
                   [[(r[k] if r[k] != '' else None) for k in keys] for r in rows])
load("player_positions.csv","positions",["frame INT","player_id INT","team TEXT","x REAL","y REAL","conf REAL","box_h REAL"])
load("possession.csv","possession",["frame INT","holder_player_id INT","team TEXT","share_1 REAL","share_2 REAL"])
load("ball.csv","ball",["frame INT","x REAL","y REAL","source TEXT","speed REAL"])
for block in re.split(r"\n(?=-- Q\d+)", (here/"queries.sql").read_text()):
    if not block.strip().startswith("-- Q"): continue
    title = block.splitlines()[0]; cur = db.execute(block)
    print("\n"+title); print(" | ".join(d[0] for d in cur.description))
    for row in cur.fetchall(): print(" | ".join(str(v) for v in row))
