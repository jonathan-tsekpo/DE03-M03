-- 1. THINGS THAT COULD SILENTLY GO WRONG
-- 2. CHECKS I COULD WRITE
-- 3. JUDGEMENT CALLS WITH NO DEFAULT ANSWER
-- 4. MEASUREMENTS

-- PRE-TEST (2026-11-26)
-- 1. What a trigger is: A trigger is an automated rule attached to a database table that fires a block of code immediately whenever a row is inserted, updated, or deleted.
-- 2. Whether it stops overselling: I suspect a trigger alone might not stop two simultaneous buyers from grabbing the last unit because both orders could check the stock at the exact same instant before either finishes updating it.
-- 3. What I am unsure about: I am not yet sure how PostgreSQL isolates two transactions happening at the exact same millisecond, or whether a trigger sees uncommitted changes from another session.


--Add to your workbench file
--Could silently go wrong: grouping by a name instead of an ID merges different people; NOT IN against a subquery containing NULL returns nothing.
--Checks I could write: duplicate emails using lower(trim(email)); orphans using NOT EXISTS or an anti-join.
--Judgement calls: which order statuses count as spend.

	• Measurement: the one-pass vs separate-queries ratio, with conditions.
	• Could silently go wrong: a relabelling CASE without ELSE turns unexpected spellings into NULL.
Decision (already in your diagnosis assumptions): the status normalisation rule. You'll reuse this exact CASE in the Monday report view and in the status clean-up.


"city","orders","mean_order","median_order","p90_order"
"Tema","7584","2906.65",660.975,6944.124
"Takoradi","7584","3109.52",692.94,7463.467999999998
"accra","7564","3003.03",681.1700000000001,7144.285999999996
"Lagos","7553","3016.55",710.68,7293.120000000001
"Abuja","7536","2975.51",668.3,7496.645
"ACCRA","7513","2955.28",703.04,7230.448
"Cape Coast","7509","3120.28",724.7,7738.965999999999
"Ho","7491","2962.93",713.26,7316.16
"Koforidua","7423","3202.09",697.37,7485.306000000002
"Kumasi","7414","3305.22",697.7950000000001,8123.76
"Sunyani","7283","3087.82",678.36,7228.292000000001
"Accra","7263","2887.32",671.86,7122.566000000002
"Techiman","7232","3104.24",686.3199999999999,7571.670000000008
"Tamale","7191","2978.22",700.19,7876
"Accra ","7067","3147.52",688.18,7364.448000000002
ecisions (for Deliverable 3): the frame you chose (ROWS, plus order_id as tie-breaker); the ranking function for the top-100; that the running total covers completed orders only and uses header totals.
Could silently go wrong: RANGE and ROWS disagreeing on tied timestamps; a missing ORDER BY in OVER turning a running total into a group total; ROW_NUMBER without a tie-breaker giving a different list each run.
Measurement: time the Part 1 query (with \timing on and without the LIMIT). You'll compare it after topics 9–11.