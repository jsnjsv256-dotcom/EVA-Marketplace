-- Transfer screenshots for wallet top-ups and membership payments.
-- Images are uploaded by the signed-in customer into a folder named after their
-- account id. The bucket is public so the Founder's payment review screen can
-- display the screenshot through its unguessable public URL.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
  values ('payment-receipts', 'payment-receipts', true, 5242880, '["image/*"]')
  on conflict (id) do nothing;

drop policy if exists "payment_receipts_insert_own" on storage.objects;
create policy "payment_receipts_insert_own" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'payment-receipts'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "payment_receipts_select_own" on storage.objects;
create policy "payment_receipts_select_own" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'payment-receipts'
    and (owner = auth.uid() or is_founder() or has_permission('payments_review'))
  );

drop policy if exists "payment_receipts_delete_own" on storage.objects;
create policy "payment_receipts_delete_own" on storage.objects
  for delete to authenticated
  using (bucket_id = 'payment-receipts' and owner = auth.uid());
