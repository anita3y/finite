-- Demo friends and sample focus data for the video. Demo friends have no password and cannot sign in.
do $$
declare
  me uuid := '2f153fd2-1c25-4b0b-a4d6-b67984a5745d';
  maya uuid := 'd0000000-0000-4000-8000-000000000001';
  jordan uuid := 'd0000000-0000-4000-8000-000000000002';
  sofia uuid := 'd0000000-0000-4000-8000-000000000003';
  base text := 'https://getfinite.vercel.app/samples/';
  pm uuid; pj uuid; ps uuid;
begin
  insert into auth.users (instance_id, id, aud, role, email, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
  values
   ('00000000-0000-0000-0000-000000000000', maya, 'authenticated', 'authenticated', 'demo.maya@finite.invalid', '{"provider":"email","providers":["email"]}', '{"name":"Maya Chen","username":"mayachen"}', now(), now()),
   ('00000000-0000-0000-0000-000000000000', jordan, 'authenticated', 'authenticated', 'demo.jordan@finite.invalid', '{"provider":"email","providers":["email"]}', '{"name":"Jordan Park","username":"jordanp"}', now(), now()),
   ('00000000-0000-0000-0000-000000000000', sofia, 'authenticated', 'authenticated', 'demo.sofia@finite.invalid', '{"provider":"email","providers":["email"]}', '{"name":"Sofia Reyes","username":"sofiar"}', now(), now())
  on conflict (id) do nothing;

  insert into public.follows (user_id, friend_id) values
   (me, maya), (maya, me), (me, jordan), (jordan, me), (me, sofia), (sofia, me),
   (maya, jordan), (jordan, maya), (maya, sofia), (sofia, maya), (jordan, sofia), (sofia, jordan)
  on conflict do nothing;

  -- friends' sessions yesterday
  insert into public.sessions (user_id, started_at, ended_at, minutes, sprite_url, frame_count, label) values
   (maya,   '2026-12-12 10:30-05', '2026-12-12 11:18-05', 48, base||'photo2.jpg', 1,   'Calc II'),
   (maya,   '2026-12-12 15:00-05', '2026-12-12 16:15-05', 75, base||'photo1.jpg', 1,   'Problem set'),
   (jordan, '2026-12-12 13:00-05', '2026-12-12 14:30-05', 90, base||'lapse2.jpg', 200, 'Studio model'),
   (sofia,  '2026-12-12 16:20-05', '2026-12-12 17:24-05', 64, base||'lapse3.jpg', 200, 'Readings');
  -- Jordan is focusing right now
  insert into public.sessions (user_id, started_at, label) values (jordan, now() - interval '18 minutes', 'Thesis draft');

  -- your sessions: past week for the streak and donut, plus last night
  insert into public.sessions (user_id, started_at, ended_at, minutes, sprite_url, frame_count, label) values
   (me, '2026-12-07 14:00-05', '2026-12-07 15:10-05', 70, base||'lapse1.jpg', 200, 'Psych readings'),
   (me, '2026-12-08 11:00-05', '2026-12-08 12:45-05', 105, base||'lapse4.jpg', 200, 'Portfolio'),
   (me, '2026-12-09 16:00-05', '2026-12-09 16:50-05', 50, base||'lapse1.jpg', 200, 'Psych readings'),
   (me, '2026-12-09 19:00-05', '2026-12-09 20:00-05', 60, base||'lapse4.jpg', 200, 'Climbing'),
   (me, '2026-12-10 13:30-05', '2026-12-10 15:00-05', 90, base||'lapse4.jpg', 200, 'Portfolio'),
   (me, '2026-12-11 10:00-05', '2026-12-11 11:15-05', 75, base||'lapse1.jpg', 200, 'Psych readings'),
   (me, '2026-12-12 18:30-05', '2026-12-12 21:30-05', 180, base||'lapse4.jpg', 200, 'Finite build'),
   (me, '2026-12-13 01:00-05', '2026-12-13 02:35-05', 95, base||'lapse1.jpg', 200, 'Finite build');

  insert into public.posts (user_id, day, summary, focus_minutes, created_at) values (maya, '2026-12-12', 'calc final in 3 days. we move', 123, '2026-12-12 21:10-05') returning id into pm;
  insert into public.posts (user_id, day, summary, focus_minutes, created_at) values (jordan, '2026-12-12', 'model is finally glued together', 90, '2026-12-12 19:40-05') returning id into pj;
  insert into public.posts (user_id, day, summary, focus_minutes, created_at) values (sofia, '2026-12-12', 'cafe reading day ☕', 64, '2026-12-12 18:05-05') returning id into ps;

  insert into public.likes (post_id, user_id) values (pm, jordan), (pm, sofia), (pj, maya), (pj, sofia), (ps, maya) on conflict do nothing;
  insert into public.comments (post_id, user_id, body, created_at) values
   (pm, jordan, 'calc final era 😭', '2026-12-12 21:20-05'),
   (pm, sofia, 'proud of u', '2026-12-12 21:32-05'),
   (pj, maya, 'it looks so good', '2026-12-12 20:01-05');
end $$;
