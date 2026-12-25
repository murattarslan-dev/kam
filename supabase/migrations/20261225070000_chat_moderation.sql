-- Sohbet denetimi (Murat 25 Ara): küfür sansürü, susturma, şikâyet bildirimi.
--
-- Sansür mesaj kaydedilmeden önce, burada yapılır: küfrün baş harfi kalır,
-- gerisi yıldızlanır ("s*****"). Küfürlü hâli hiçbir yere yazılmaz. Genel,
-- boy ve özel sohbet için geçerlidir; telefon bildirimi de tablodaki sansürlü
-- metni okur. Kelimeler bad_words'te: yeni kelime için uygulama güncellemesi
-- gerekmez.
--
-- Sunucu tarafı: supabase/functions/game/mod.ts ve push.ts (sikayet).

-- ---------------------------------------------------------- yasaklı kelimeler

-- kok: bu harflerle başlayan her kelime (ekleriyle). tam: yalnız kelimenin
-- kendisi. Türkçe harfler kendisi olarak yazılır, "ı" ile "i" ayrıdır:
-- "sikinti", "götürmek", "I got", "I am", "amin" sansürlenmesin diye kısa
-- kökler tek tek tam olarak listelidir. Yalnız küçük harf.
create table public.bad_words (
  word text primary key check (word ~ '^[a-zçğıöşü]+( [a-zçğıöşü]+)*$'),
  kind text not null default 'tam' check (kind in ('tam', 'kok')),
  created_at timestamptz not null default now()
);
alter table public.bad_words enable row level security;
revoke all on public.bad_words from anon, authenticated;

insert into public.bad_words (kind, word)
select 'kok', unnest(string_to_array(
  'siktir,sıktır git,sıktırgit,sktir,siktr,sktr,sikerim,sikeri,sikerler,sikeyim,sikeyi,'
  'sikiyim,sikiyi,sikecek,sikece,sikicem,sikcem,sikiş,sikik,siktiğ,siktig,'
  'sikko,sikimsonik,sikindirik,sikimde,sikime,sikmek,sikmiş,sikmis,siksin,'
  'sıkeyim,sıkerim,siqtir,siqerim,'
  'amına,amını,amınd,amınoğ,amınog,amcık,amcığ,aminak,aminako,amina ko,'
  'amina go,amina sok,amnako,amnskm,amugako,'
  'orospu,orosbu,orspu,oruspu,orosp,yarrak,yarrağ,yarrag,yarağ,'
  'taşak,taşşak,taşağ,tassak,'
  'pezevenk,pezeveng,pezevengi,gavat,gavad,ibne,ibine,ipne,kaltak,kaltağ,'
  'kahpe,sürtük,sürtüğ,surtuk,fahişe,fahise,puşt,piç,yavşak,yavsak,'
  'yavşağ,yavsag,dalyarak,dalyarag,götver,gotver,götlek,gotlek,götlal,götoş,'
  'götün,götüm,gotun,gotum,şerefsiz,serefsiz,'
  'fuck,fück,motherf,bullshit,bitch,bıtch,asshole,arsehole,'
  'nigger,nıgger,faggot,whore,slut,dickhead,cocksuck', ','))
on conflict do nothing;

insert into public.bad_words (kind, word)
select 'tam', unnest(string_to_array(
  'sıktır,sik,siki,sikim,sikin,sikini,sikine,sikimi,siker,sikti,siktim,siktin,sikem,'
  'siken,sikme,sikilmiş,sikis,skm,skrm,skerim,skeyim,'
  'amk,amq,aq,aqk,amınak,amcik,amcigi,amuna,'
  'yarak,oç,oçlar,oçun,oruspuçocuğu,orospuçocuğu,piçler,picler,piclik,'
  'göt,götü,götünü,götüne,götten,götler,götlük,gotunu,gotune,'
  'shit,shıt,shits,shitty,shithead,shithole,cunt,cunts,nigga,nıgga,niggas,'
  'fck,fuk,stfu,ass,pussy,dick,dıck,retard,retarded', ','))
on conflict do nothing;

-- Kelimenin aranacak kalıbı. Uzatma ("siiiktir", ortadaki ünsüzde en az üç
-- harf: "sürttük" masumdur) ve araya nokta, çizgi,
-- yıldız koyma ("a.m.k") yakalanır; harf harf boşluklu yazım ("a m k") üç
-- harften uzun kelimelerde.
create or replace function public.bad_word_pattern(p_word text, p_kind text)
returns text language sql immutable set search_path = '' as $$
  select '\m(?:' || solid
    || case when p_kind = 'kok' then '[a-zçğıöşü]*' else '' end
    || case when char_length(p_word) >= 3 and position(' ' in p_word) = 0
            then '|' || spaced else '' end
    || ')\M'
  from (
    select
      replace(string_agg(case when c = ' ' then ' '
                   when i = char_length(p_word) or c ~ '[aeıioöuü]' then c || '+'
                   else '(?:' || c || '|' || c || '{3,})' end,
                 '[.*_-]?' order by i), '[.*_-]? [.*_-]?', ' +') as solid,
      string_agg(c, ' ' order by i) as spaced
    from regexp_split_to_table(p_word, '') with ordinality as t(c, i)
  ) x
$$;
revoke execute on function public.bad_word_pattern(text, text)
  from public, anon, authenticated;

-- Metindeki küfürleri baş harfleri kalacak şekilde yıldızlar. Uzunluk
-- değişmez.
create or replace function public.censor_text(p_text text)
returns text language plpgsql stable security definer set search_path = '' as $$
declare
  -- Harf harf çevrilir ki yerler aslıyla aynı kalsın: Türkçe küçük harf
  -- (I→ı, İ→i), şapkalılar ve harf yerine yazılan rakam/işaretler. 4 ve 5 yok:
  -- "45s" küfür değildir.
  folded text := translate(p_text,
    'ABCÇDEFGĞHIİJKLMNOÖPQRSŞTUÜVWXYZâîûÂÎÛ013@$',
    'abcçdefgğhıijklmnoöpqrsştuüvwxyzaiuaiuoieas');
  pat text;
  res text := p_text;
  pos int := 1;
  s int;
  e int;
  hit text;
begin
  -- Çıkartma bir addır, metin değil.
  if p_text ~ '^\s*:stk:[a-z]+_[0-9]+:\s*$' then return p_text; end if;
  select string_agg(public.bad_word_pattern(word, kind), '|') into pat
  from public.bad_words;
  if pat is null then return p_text; end if;
  loop
    s := regexp_instr(folded, pat, pos, 1, 0);
    exit when s = 0;
    e := regexp_instr(folded, pat, pos, 1, 1);
    hit := substr(p_text, s, e - s);
    res := overlay(res
      -- "a m k" boşluklu yazımda yalnız ilk harf kalır.
      placing case when hit ~ '^\S( \S)+$'
        then left(hit, 1) || regexp_replace(substr(hit, 2), '\S', '*', 'g')
        else regexp_replace(hit, '(?<=\S)\S', '*', 'g') end
      from s for e - s);
    pos := e;
    exit when pos > char_length(folded);
  end loop;
  return res;
end $$;
revoke execute on function public.censor_text(text) from public, anon, authenticated;

-- ----------------------------------------------------------------- susturma

create table public.chat_mutes (
  player_id uuid primary key references public.profiles(id) on delete cascade,
  until timestamptz not null,
  muted_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);
-- Yazan ve okuyan yalnız game işlevi; oyuncu süresini mesajı reddedilince
-- öğrenir.
alter table public.chat_mutes enable row level security;
revoke all on public.chat_mutes from anon, authenticated;

-- Üç sohbetin ortak kapısı: susturulan yazamaz (MU001, ayrıntıda bitiş
-- zamanı), küfür yıldızlanır.
create or replace function public.chat_guard()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  t timestamptz;
begin
  -- Sunucu/sistem satırı (boya katıldı vb.).
  if auth.uid() is null then return new; end if;
  select until into t from public.chat_mutes
  where player_id = auth.uid() and until > now();
  if t is not null then
    raise exception 'sohbet: susturuldu'
      using errcode = 'MU001', detail = to_char(t at time zone 'UTC',
        'YYYY-MM-DD"T"HH24:MI:SS"Z"');
  end if;
  new.body := public.censor_text(new.body);
  return new;
end $$;
revoke execute on function public.chat_guard() from public, anon, authenticated;

create trigger chat_messages_guard before insert on public.chat_messages
  for each row execute function public.chat_guard();
create trigger private_messages_guard before insert on public.private_messages
  for each row execute function public.chat_guard();
create trigger oba_messages_guard before insert on public.oba_messages
  for each row execute function public.chat_guard();

-- ------------------------------------------------------ şikâyet ve denetçiler

create table public.moderators (
  player_id uuid primary key references public.profiles(id) on delete cascade
);
alter table public.moderators enable row level security;
revoke all on public.moderators from anon, authenticated;
grant select on public.moderators to authenticated;
create policy "moderators_read_own" on public.moderators for select to authenticated
  using (player_id = auth.uid());

alter table public.player_reports add column handled_at timestamptz;
create index player_reports_open_idx on public.player_reports (reported)
  where handled_at is null;
alter table public.player_reports drop constraint player_reports_context_check;
alter table public.player_reports add constraint player_reports_context_check
  check (context in ('profil', 'genel', 'ozel', 'boy'));

-- Boy sohbeti eklendi; mesaj metni sunucudan kopyalanır.
create or replace function public.prepare_report()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.reporter is distinct from auth.uid() then
    raise exception 'şikâyet: yalnız kendi adına' using errcode = '42501';
  end if;
  if (select count(*) from public.player_reports
      where reporter = new.reporter and created_at > now() - interval '1 day') >= 20 then
    raise exception 'şikâyet: günlük sınır' using errcode = 'P0429';
  end if;
  new.created_at := now();
  new.handled_at := null;
  new.message_body := null;
  if new.message_id is not null and new.context = 'genel' then
    select body into new.message_body from public.chat_messages
    where id = new.message_id and player_id = new.reported;
  elsif new.message_id is not null and new.context = 'ozel' then
    select body into new.message_body from public.private_messages
    where id = new.message_id and sender = new.reported and recipient = new.reporter;
  elsif new.message_id is not null and new.context = 'boy' then
    select m.body into new.message_body from public.oba_messages m
    where m.id = new.message_id and m.player_id = new.reported
      and m.oba_id = (select oba_id from public.oba_members
                      where player_id = new.reporter);
  end if;
  return new;
end $$;
revoke execute on function public.prepare_report() from public, anon, authenticated;

-- Yeni şikâyet denetçilerin telefonuna: kuyruğa yazılır, dakikada bir
-- çalışan kam-push gönderir. Bekleyen varken gelen yenisi ayrı bildirim olmaz.
create or replace function public.report_notify()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.push_queue (player_id, key, due_at, data)
  select player_id, 'sikayet', now(),
         jsonb_build_object('kind', 'sikayet', 'report', new.id)
  from public.moderators
  on conflict (player_id, key) do update set data = excluded.data;
  return new;
end $$;
revoke execute on function public.report_notify() from public, anon, authenticated;
create trigger player_reports_notify after insert on public.player_reports
  for each row execute function public.report_notify();
