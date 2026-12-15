begin;

do $policies$
declare t record;
begin
  for t in select tablename from pg_catalog.pg_tables where schemaname='cms'
  loop
    execute pg_catalog.format(
      'create policy browser_roles_denied on cms.%I for all to anon, authenticated using (false) with check (false)',
      t.tablename
    );
  end loop;
end;
$policies$;

do $indexes$
declare fk record; index_name text;
begin
  for fk in
    select c.relname as table_name,a.attname as column_name
    from pg_catalog.pg_constraint con
    join pg_catalog.pg_class c on c.oid=con.conrelid
    join pg_catalog.pg_namespace n on n.oid=c.relnamespace
    join pg_catalog.pg_attribute a on a.attrelid=c.oid and a.attnum=con.conkey[1]
    where con.contype='f' and n.nspname='cms' and cardinality(con.conkey)=1
      and not exists (
        select 1 from pg_catalog.pg_index i
        where i.indrelid=con.conrelid and i.indisvalid and i.indnkeyatts>=1 and i.indkey[0]=con.conkey[1]
      )
  loop
    index_name := pg_catalog.left('ix_'||fk.table_name||'_'||fk.column_name||'_fk',60);
    execute pg_catalog.format('create index if not exists %I on cms.%I (%I)',index_name,fk.table_name,fk.column_name);
  end loop;
end;
$indexes$;
commit;
