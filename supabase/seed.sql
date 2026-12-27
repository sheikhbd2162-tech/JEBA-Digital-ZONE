insert into public.categories(name,sort_order) values
('NID Services',1),('Birth Registration',2),('Passport Services',3),('TIN & Tax Services',4),
('Document & ID Card Preparation',5),('SIM Operator Support',6),('NID & Own SIM Information',7),
('Device & IMEI Verification',8),('Authorized Communication Record Assistance',9),
('Own Device Location Services',10),('Mobile Financial Services Assistance',11),('COVID Vaccination Documents',12)
on conflict(name) do nothing;
insert into public.services(category_id,name,description,price)
select c.id,v.name,v.description,v.price from (values
('NID Services','NID Application Guidance','নিজের NID আবেদন প্রক্রিয়ায় বৈধ সহায়তা',100::numeric),
('NID Services','NID Document Preparation','নিজের সরবরাহকৃত বৈধ নথি প্রস্তুতিতে সহায়তা',80::numeric),
('Birth Registration','Birth Registration Application Assistance','জন্মনিবন্ধন আবেদন প্রক্রিয়ায় সহায়তা',150::numeric),
('Passport Services','e-Passport Application Assistance','পাসপোর্ট আবেদন প্রস্তুতিতে সহায়তা',300::numeric),
('TIN & Tax Services','e-TIN Registration Assistance','নিজের e-TIN নিবন্ধন সহায়তা',200::numeric),
('TIN & Tax Services','Tax Return Preparation Assistance','কর রিটার্ন প্রস্তুতিতে সহায়তা',350::numeric),
('Device & IMEI Verification','Own Device IMEI Verification Guidance','নিজের ডিভাইস যাচাইয়ের নির্দেশনা',50::numeric),
('COVID Vaccination Documents','Vaccination Certificate Assistance','নিজের টিকা নথি সংগ্রহে বৈধ সহায়তা',50::numeric)
) as v(category,name,description,price)
join public.categories c on c.name=v.category
where not exists(select 1 from public.services s where s.name=v.name);
