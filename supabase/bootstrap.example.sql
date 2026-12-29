-- Contoh untuk proyek Supabase baru khusus laundry. Jalankan SETELAH schema.sql.
-- Buat satu workspace, state kosong tanpa data pelanggan, dan dua layanan contoh:
with w as (insert into public.laundry_workspaces(name) values('Bilas Laundry') returning id)
insert into public.laundry_state(workspace_id,state)
select id,jsonb_build_object('version',1,'settings',jsonb_build_object('name','Bilas Laundry','address','','phone','','footer','Terima kasih!'),
'customers','[]'::jsonb,'orders','[]'::jsonb,'expenses','[]'::jsonb,
'services',jsonb_build_array(
jsonb_build_object('id','svc1','name','Cuci Komplit Reguler','unit','kg','price',7000,'duration',48,'active',true,'desc','Cuci, kering, setrika dan lipat'),
jsonb_build_object('id','svc2','name','Cuci Komplit Express','unit','kg','price',12000,'duration',6,'active',true,'desc','Express')))
from w;

-- Ambil ID workspace:
select id,name from public.laundry_workspaces;

-- Buat akun pengguna melalui Dashboard > Authentication > Users.
-- Atur role HANYA lewat SQL Editor, misalnya:
-- insert into public.laundry_staff(workspace_id,user_id,role)
-- select '<WORKSPACE_UUID>'::uuid,id,'admin' from auth.users where email='<EMAIL_ADMIN>';
-- insert into public.laundry_staff(workspace_id,user_id,role)
-- select '<WORKSPACE_UUID>'::uuid,id,'kasir' from auth.users where email='<EMAIL_KASIR>';
