INSERT INTO preferences.profiles (user_id,name,is_active,is_default)
SELECT id,'Primary',true,true FROM identity.users WHERE first_name='Ada';
SELECT pg_temp.reject('23505', $$INSERT INTO preferences.profiles (user_id,name,is_active)
    SELECT user_id,'Other',true FROM preferences.profiles$$);
SELECT pg_temp.reject('23505', $$INSERT INTO preferences.profiles (user_id,name,is_default)
    SELECT user_id,'Other',true FROM preferences.profiles$$);
SELECT pg_temp.reject('23503', $$INSERT INTO preferences.profile_versions
    (profile_id,user_id,version,student_count,minimum_capacity)
    SELECT p.id,u.id,1,20,20 FROM preferences.profiles p JOIN identity.users u ON p.user_id<>u.id$$);
INSERT INTO preferences.profile_versions (profile_id,user_id,version,student_count,minimum_capacity)
SELECT id,user_id,1,20,20 FROM preferences.profiles;
SELECT pg_temp.reject('23514', $$UPDATE preferences.profile_versions SET minimum_capacity=19$$);
SELECT pg_temp.reject('23514', $$INSERT INTO preferences.environmental_targets
    SELECT id,1,25,20 FROM preferences.profile_versions$$);
INSERT INTO preferences.environmental_targets SELECT id,1,20,23 FROM preferences.profile_versions;
INSERT INTO preferences.ahp_criteria SELECT p.id,t.id FROM preferences.profile_versions p CROSS JOIN telemetry.measurement_types t;
INSERT INTO preferences.ahp_comparisons SELECT id,1,2,3,true FROM preferences.profile_versions;
SELECT pg_temp.reject('23514', $$UPDATE preferences.ahp_comparisons SET second_criterion_id=1$$);
SELECT pg_temp.reject('23514', $$UPDATE preferences.ahp_comparisons SET first_criterion_id=3$$);
SELECT pg_temp.reject('23514', $$UPDATE preferences.ahp_comparisons SET strength=2$$);
SELECT pg_temp.reject('23514', $$UPDATE preferences.ahp_comparisons SET strength=0$$);
SELECT pg_temp.reject('23505', $$INSERT INTO preferences.ahp_comparisons SELECT * FROM preferences.ahp_comparisons$$);

INSERT INTO decision.comfort_profiles (name) VALUES ('Test');
INSERT INTO decision.comfort_profile_versions (comfort_profile_id,version) SELECT id,1 FROM decision.comfort_profiles;
INSERT INTO decision.comfort_profile_criteria SELECT id,1,'{"test":true}' FROM decision.comfort_profile_versions;
UPDATE decision.comfort_profile_versions SET published_at=now();
SELECT pg_temp.reject('23514', $$DELETE FROM decision.comfort_profile_criteria$$);
INSERT INTO decision.safety_rule_versions (version,rules) VALUES (1,'{"test":true}');
CREATE TEMP VIEW run_inputs AS
SELECT p.user_id,p.id AS profile_version_id,c.id AS comfort_profile_version_id,s.id AS safety_rule_version_id
FROM preferences.profile_versions p CROSS JOIN decision.comfort_profile_versions c CROSS JOIN decision.safety_rule_versions s;
SELECT pg_temp.reject('23514', $$INSERT INTO decision.recommendation_runs
    (user_id,profile_version_id,comfort_profile_version_id,safety_rule_version_id,algorithm_version,evaluated_at,status,duration_ms)
    SELECT *, 'test',now(),'completed',3 FROM run_inputs$$);
UPDATE preferences.profile_versions SET published_at=now();
SELECT pg_temp.reject('23514', $$UPDATE preferences.profile_versions SET published_at=NULL$$);
SELECT pg_temp.reject('23514', $$UPDATE preferences.environmental_targets SET maximum=24$$);
SELECT pg_temp.reject('23514', $$DELETE FROM preferences.ahp_comparisons$$);
SELECT pg_temp.reject('23514', $$INSERT INTO preferences.schedule_preferences
    SELECT id,now(),60,0,true FROM preferences.profile_versions$$);
SELECT pg_temp.reject('23503', $$INSERT INTO decision.recommendation_runs
    (user_id,profile_version_id,comfort_profile_version_id,safety_rule_version_id,algorithm_version,evaluated_at,status,duration_ms)
    SELECT u.id,profile_version_id,comfort_profile_version_id,safety_rule_version_id,'test',now(),'completed',3
    FROM run_inputs i JOIN identity.users u ON i.user_id<>u.id$$);
INSERT INTO decision.recommendation_runs
    (user_id,profile_version_id,comfort_profile_version_id,safety_rule_version_id,algorithm_version,evaluated_at,status,duration_ms)
SELECT *, 'test',now(),'completed',3 FROM run_inputs;
INSERT INTO decision.recommendation_room_scores
SELECT d.id,r.id,true,'{}',1,0.8 FROM decision.recommendation_runs d CROSS JOIN rooms.rooms r WHERE code='A';
SELECT pg_temp.reject('23514', $$INSERT INTO decision.recommendation_room_scores
    SELECT d.id,r.id,true,'{}',2,1.1 FROM decision.recommendation_runs d CROSS JOIN rooms.rooms r WHERE code='B'$$);
INSERT INTO decision.recommendation_room_scores
SELECT d.id,r.id,false,'{missing}',NULL,NULL FROM decision.recommendation_runs d CROSS JOIN rooms.rooms r WHERE code='B';
SELECT pg_temp.reject('23514', $$INSERT INTO decision.recommendation_criterion_results
    SELECT run_id,room_id,1,-1,0.8,0.8 FROM decision.recommendation_room_scores WHERE eligible$$);
INSERT INTO decision.recommendation_input_snapshots
SELECT id,1,'{"rooms":[],"availability":[],"measurements":[]}' FROM decision.recommendation_runs;
SELECT pg_temp.reject('23514', $$DELETE FROM decision.recommendation_input_snapshots$$);
