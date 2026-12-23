-- Football tracking SQL: 10 queries on ONE short clip (445 frames, 22 tracked ids).
-- Units are pixels after camera-motion correction, not metres.

-- Q1 Players per team (GROUP BY, COUNT DISTINCT)
SELECT team, COUNT(DISTINCT player_id) AS players, COUNT(*) AS detections
FROM positions GROUP BY team ORDER BY players DESC;

-- Q2 Most-tracked players with RANK (window function)
SELECT player_id, team, COUNT(*) AS frames,
       RANK() OVER (ORDER BY COUNT(*) DESC) AS rnk
FROM positions GROUP BY player_id, team
ORDER BY rnk LIMIT 8;

-- Q3 Average position per team, with each team's share of all detections (window SUM)
SELECT team, ROUND(AVG(x),1) AS avg_x, ROUND(AVG(y),1) AS avg_y, COUNT(*) AS n,
       ROUND(100.0*COUNT(*)/SUM(COUNT(*)) OVER (),1) AS pct_of_detections
FROM positions GROUP BY team;

-- Q4 Ball tracking quality: share of frames by source (GROUP BY + window total)
SELECT source, COUNT(*) AS frames,
       ROUND(100.0*COUNT(*)/SUM(COUNT(*)) OVER (),1) AS pct
FROM ball GROUP BY source ORDER BY frames DESC;

-- Q5 Possession spells: consecutive frames with the same holder (gaps-and-islands, ROW_NUMBER)
WITH held AS (
  SELECT frame, holder_player_id AS holder FROM possession WHERE holder_player_id IS NOT NULL
), grp AS (
  SELECT frame, holder,
         frame - ROW_NUMBER() OVER (PARTITION BY holder ORDER BY frame) AS g
  FROM held
)
SELECT holder, MIN(frame) AS start_frame, MAX(frame) AS end_frame, COUNT(*) AS frames
FROM grp GROUP BY holder, g ORDER BY start_frame;

-- Q6 Ball speed, 5-frame moving average on frames where the ball was actually seen (AVG OVER ROWS)
SELECT frame, ROUND(speed,1) AS speed,
       ROUND(AVG(speed) OVER (ORDER BY frame ROWS BETWEEN 4 PRECEDING AND CURRENT ROW),1) AS speed_ma5
FROM ball WHERE source='seen' AND speed IS NOT NULL
ORDER BY frame LIMIT 10;

-- Q7 Distance travelled per player via LAG in a CTE (pixel units)
WITH step AS (
  SELECT player_id, team, frame, x, y,
         LAG(x) OVER (PARTITION BY player_id ORDER BY frame) AS px,
         LAG(y) OVER (PARTITION BY player_id ORDER BY frame) AS py
  FROM positions
)
SELECT player_id, team,
       ROUND(SUM(SQRT((x-px)*(x-px)+(y-py)*(y-py))),0) AS dist_px
FROM step WHERE px IS NOT NULL
GROUP BY player_id, team ORDER BY dist_px DESC LIMIT 8;

-- Q8 Team width (x-spread) per frame, then average per team (CTE + aggregate of aggregate)
WITH spread AS (
  SELECT frame, team, MAX(x)-MIN(x) AS width_px
  FROM positions WHERE team IN ('Team A','Team B')
  GROUP BY frame, team HAVING COUNT(*) >= 5
)
SELECT team, COUNT(*) AS frames, ROUND(AVG(width_px),0) AS avg_width_px
FROM spread GROUP BY team;

-- Q9 JOIN positions with possession: Team B average x when Team B has the ball vs not (CASE)
-- CAVEAT: 66 of the 76 no-holder frames are after frame 289, where the camera has moved, so the gap
-- mostly reflects time/camera position, NOT tactics. Kept as a JOIN + CASE example only.
SELECT CASE WHEN p.team = 'Team B' THEN 'Team B in possession' ELSE 'Team B out of possession' END AS phase,
       COUNT(*) AS detections, ROUND(AVG(pos.x),1) AS avg_x
FROM positions pos JOIN possession p ON p.frame = pos.frame
WHERE pos.team = 'Team B'
GROUP BY phase;

-- Q10 Top-3 biggest single-frame jumps per team, a sanity check for ID switches (ROW_NUMBER PARTITION BY)
-- Result: largest jump is 24 px, so no sign of ID switches in this clip.
WITH step AS (
  SELECT player_id, team, frame,
         SQRT((x-LAG(x) OVER w)*(x-LAG(x) OVER w)+(y-LAG(y) OVER w)*(y-LAG(y) OVER w)) AS jump_px
  FROM positions WINDOW w AS (PARTITION BY player_id ORDER BY frame)
), ranked AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY team ORDER BY jump_px DESC) AS rn
  FROM step WHERE jump_px IS NOT NULL
)
SELECT team, player_id, frame, ROUND(jump_px,0) AS jump_px FROM ranked WHERE rn <= 3 ORDER BY team, rn;
