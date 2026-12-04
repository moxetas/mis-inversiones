-- Moxetas Invest: despertador de las noticias. Pegar en Supabase › SQL Editor › New query › Run (una vez).
-- GitHub solo lanza la descarga de noticias una o dos veces al día aunque esté programada cada hora.
-- Esto hace que Supabase le avise cada hora (minuto 23) para que la lance. Necesita una clave de GitHub
-- que SOLO puede lanzar tareas de este repositorio: se guarda cifrada en el Vault de Supabase.
-- Antes de pulsar Run, cambia PEGA_AQUI_LA_CLAVE por la clave (empieza por github_pat_). Se puede volver a
-- ejecutar cuando caduque la clave, con la nueva: sustituye la anterior.
-- Para quitarlo: select cron.unschedule('noticias-cada-hora');

create extension if not exists pg_cron;
create extension if not exists pg_net;

-- 1. Guardar la clave en el Vault (o cambiarla si ya estaba)
do $$
declare
  clave text := 'PEGA_AQUI_LA_CLAVE';
  sid uuid;
begin
  if clave not like 'github_pat_%' then
    raise exception 'Falta pegar la clave de GitHub en lugar de PEGA_AQUI_LA_CLAVE';
  end if;
  select id into sid from vault.secrets where name = 'github_noticias';
  if sid is null then
    perform vault.create_secret(clave, 'github_noticias', 'Lanza la descarga de noticias de Moxetas Invest');
  else
    perform vault.update_secret(sid, clave);
  end if;
end $$;

-- 2. Programar el aviso cada hora
select cron.schedule('noticias-cada-hora', '23 * * * *', $cmd$
  select net.http_post(
    url := 'https://api.github.com/repos/moxetas/mis-inversiones/actions/workflows/noticias.yml/dispatches',
    body := '{"ref":"main"}'::jsonb,
    headers := jsonb_build_object(
      'Authorization', 'Bearer ' || (select decrypted_secret from vault.decrypted_secrets where name = 'github_noticias'),
      'Accept', 'application/vnd.github+json',
      'X-GitHub-Api-Version', '2022-11-28',
      'User-Agent', 'moxetas-invest',
      'Content-Type', 'application/json')
  );
$cmd$);

-- 3. Lanzarlo ya una vez, para probar. Para ver si GitHub lo aceptó, al cabo de unos segundos ejecuta:
--    select status_code, content from net._http_response order by id desc limit 1;
--    204 = bien · 401 = clave mal copiada · 403 o 404 = a la clave le falta el permiso «Actions: Read and write»
select net.http_post(
  url := 'https://api.github.com/repos/moxetas/mis-inversiones/actions/workflows/noticias.yml/dispatches',
  body := '{"ref":"main"}'::jsonb,
  headers := jsonb_build_object(
    'Authorization', 'Bearer ' || (select decrypted_secret from vault.decrypted_secrets where name = 'github_noticias'),
    'Accept', 'application/vnd.github+json',
    'X-GitHub-Api-Version', '2022-11-28',
    'User-Agent', 'moxetas-invest',
    'Content-Type', 'application/json')
) as aviso_enviado;
