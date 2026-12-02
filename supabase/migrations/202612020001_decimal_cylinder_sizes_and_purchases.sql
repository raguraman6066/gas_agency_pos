alter table public.products
  drop constraint if exists products_size_kg_finite_check,
  alter column size_kg type numeric using size_kg::numeric,
  add constraint products_size_kg_finite_check check (size_kg < 'Infinity'::numeric);

create or replace function public.record_stock_movement(
  p_product_id uuid, p_filled_change integer, p_empty_change integer,
  p_note text, p_kind text, p_damaged_change integer
)
returns void
language plpgsql
security definer
set search_path = public, auth
as $$
begin
  if not public.is_agency_admin() then raise exception 'Administrator access required'; end if;
  if coalesce(trim(p_note), '') = '' or not coalesce(case
    when p_kind = 'Adjustment' then p_damaged_change = 0 and (p_filled_change <> 0 or p_empty_change <> 0)
    when p_kind in ('Distributor receipt', 'Purchase') then p_filled_change >= 0 and p_empty_change >= 0
      and (p_filled_change > 0 or p_empty_change > 0) and p_damaged_change = 0
    when p_kind = 'Exchange' then p_filled_change < 0 and p_empty_change = -p_filled_change
      and p_damaged_change = 0
    when p_kind = 'Damage' then p_filled_change <= 0 and p_empty_change <= 0
      and p_damaged_change > 0 and p_damaged_change = -p_filled_change - p_empty_change
    else false end, false) then raise exception 'Invalid stock movement or missing reason'; end if;
  update public.inventory
    set filled = filled + p_filled_change, empty = empty + p_empty_change,
        damaged = damaged + p_damaged_change
    where product_id = p_product_id and filled + p_filled_change >= booked
      and empty + p_empty_change >= 0 and damaged + p_damaged_change >= 0;
  if not found then raise exception 'Adjustment would create negative or already-booked stock'; end if;
  insert into public.inventory_movements(product_id, kind, filled_change, empty_change, damaged_change, note)
    values (p_product_id, p_kind, p_filled_change, p_empty_change, p_damaged_change, p_note);
end
$$;

notify pgrst, 'reload schema';
