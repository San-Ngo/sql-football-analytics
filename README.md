# SQL on football tracking data (one short clip)

Ten SQL queries (SQLite) on the output of my own computer-vision pipeline,
[Match Video Tracker](https://github.com/San-Ngo/match_video_tracker): player tracks, ball detections and possession.

**Scope, stated plainly:** one short clip, 445 frames, 22 tracked ids, 2 pass events. Coordinates are pixels after
camera-motion correction, not metres. This is a SQL exercise on real data, not a match analysis.

## Run
```
python3 run.py      # loads data/*.csv into in-memory SQLite, runs queries.sql, prints results
```
Output of my last run is in `results.txt`.

## What the queries use
| Query | Technique |
|---|---|
| Q1, Q3, Q4 | GROUP BY, COUNT DISTINCT, SUM() OVER () for percentages |
| Q2 | RANK() OVER |
| Q5 | Possession spells with gaps-and-islands (ROW_NUMBER) |
| Q6 | Moving average with ROWS BETWEEN |
| Q7 | LAG inside a CTE, distance per player |
| Q8 | CTE then aggregate of an aggregate, HAVING |
| Q9 | JOIN + CASE |
| Q10 | ROW_NUMBER() OVER (PARTITION BY ...) top-N per group |

## Findings (and their limits)
- 12 Team A, 8 Team B and 2 unassigned ids; the ball is seen in 34% of frames, estimated in 30%, lost in 36%.
- Possession shows six spells, all Team B (holders 12, 17, 14); the clip has no Team A possession.
- No single-frame jump above 24 px, so no sign of identity switches in this clip.
- Q9 (in/out of possession) is **confounded by camera movement** and is kept only as a JOIN + CASE example (see the comment in queries.sql).
- Q2 ties at 445 frames for many ids, so the rank column shows several 1s.

Data was derived by my pipeline; the SQL was run on those exports (`data/`).
