-- Duplicate detection SQL helper used by classify_issue / detect_duplicates edge functions.
-- Combines PostGIS radius search with pgvector cosine similarity.

create or replace function public.find_duplicate_candidates(
  p_embedding vector(768),
  p_lat double precision,
  p_lon double precision,
  p_category_slug text default null,
  p_radius_m double precision default 200,
  p_similarity_threshold double precision default 0.85
) returns table (
  id uuid,
  title text,
  distance_m double precision,
  similarity double precision,
  support_count int,
  status public.issue_status
) language sql stable as $$
  select
    i.id,
    i.title,
    st_distance(i.location, st_setsrid(st_point(p_lon, p_lat), 4326)::geography) as distance_m,
    1 - (i.image_embedding <=> p_embedding) as similarity,
    i.support_count,
    i.status
  from public.issues i
  where i.image_embedding is not null
    and st_dwithin(
      i.location,
      st_setsrid(st_point(p_lon, p_lat), 4326)::geography,
      p_radius_m
    )
    and i.status not in ('resolved', 'closed', 'closed_hidden')
    and (
      p_category_slug is null
      or i.category_id = (select id from public.issue_categories where slug = p_category_slug)
    )
    and (1 - (i.image_embedding <=> p_embedding)) >= p_similarity_threshold
  order by (1 - (i.image_embedding <=> p_embedding)) desc
  limit 5;
$$;

grant execute on function public.find_duplicate_candidates(vector, double precision, double precision, text, double precision, double precision) to authenticated, service_role;
