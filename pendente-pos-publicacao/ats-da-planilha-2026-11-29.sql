-- Atualiza as ATs da plataforma a partir da planilha "Registro de ATs - NTec" (lida em 29/11/2026).
-- Rodar no SQL Editor do Supabase de produção. Pode rodar de novo sem duplicar.
--
--   1. time_comercial: grava/atualiza as 11 pessoas da aba Time.
--   2. ats: casa pelo ID do card (pipedrive_deal_id). AT que falta é criada (origem 'planilha');
--      AT que existe recebe os campos da planilha que vierem preenchidos (vazio não apaga nada).
--   3. at_eventos: grava os eventos da aba Histórico que faltam no log (marcada e remarcadas).
--      O status e a data atual saem do log pelo trigger, como no resto da plataforma.
--      Ressalva: nas ATs com card, o Pipedrive manda no status e a sincronização diária pode mudar.

BEGIN;

CREATE FUNCTION pg_temp.ts(t text) RETURNS timestamptz LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN btrim(coalesce(t, '')) = '' THEN NULL
    ELSE to_timestamp(t, 'DD/MM/YYYY HH24:MI')::timestamp AT TIME ZONE 'America/Sao_Paulo' END;
$$;

-- 1. Time --------------------------------------------------------------------------------------
INSERT INTO time_comercial (login, nome, papel, apelidos, pipedrive_hunter_option_id, pipedrive_user_id, ativo) VALUES
  ('augustus.rivas',   'Augustus Rivas',   'cn',     ARRAY['Augustus','Augustus Rivas'], 424, 26429856, true),
  ('sophia.labadessa', 'Sophia Labadessa', 'cn',     ARRAY['Sophia','Sophia Labadessa','Sophia Labadaseea','Sosie'], 572, 28655068, true),
  ('leonardo.blanco',  'Leonardo Blanco',  'cn',     ARRAY['Leonardo','Leonardo Blanco'], 575, 28949967, true),
  ('manu.issi',        'Manu Issi',        'cn',     ARRAY['Manu','Manu Issi'], 427, 28963332, true),
  ('beatriz.torres',   'Beatriz Torres',   'cn',     ARRAY['Beatriz','Beatriz Torres'], 394, 25908984, true),
  ('enzo.camargos',    'Enzo Camargos',    'hunter', ARRAY['Enzo','Enzo Camargos'], 708, NULL, true),
  ('joao.nascimento',  'João Nascimento',  'hunter', ARRAY['João','João Nascimento'], 710, NULL, true),
  ('yasmin.aguiar',    'Yasmin Aguiar',    'hunter', ARRAY['Yasmin','Yasmin Aguiar'], 709, NULL, true),
  ('mariana.altali',   'Mariana Altali',   'hunter', ARRAY['Mariana','Mariana Altali'], 707, NULL, true),
  ('gabriela.batista', 'Gabriela Batista', 'hunter', ARRAY['Gabriela','Gabriela Batista'], 712, NULL, true),
  ('lais.miranda',     'Lais Miranda',     'hunter', ARRAY['Lais','Lais Miranda'], 711, NULL, true)
ON CONFLICT (login) DO UPDATE SET
  nome = EXCLUDED.nome, papel = EXCLUDED.papel, apelidos = EXCLUDED.apelidos,
  pipedrive_hunter_option_id = EXCLUDED.pipedrive_hunter_option_id,
  pipedrive_user_id = coalesce(EXCLUDED.pipedrive_user_id, time_comercial.pipedrive_user_id),
  ativo = EXCLUDED.ativo;

-- Liga o login à conta da plataforma pelo e-mail (login@...), quando ainda não está ligado.
UPDATE time_comercial t SET user_id = u.id
FROM auth.users u
WHERE t.user_id IS NULL
  AND lower(split_part(u.email, '@', 1)) = t.login
  AND NOT EXISTS (SELECT 1 FROM time_comercial o WHERE o.user_id = u.id);

-- 2. ATs ---------------------------------------------------------------------------------------
CREATE TEMP TABLE pl (
  card bigint PRIMARY KEY, registrada text, hunter text, cn text, canal text, empresa text,
  prospect text, cargo text, setor text, linkedin text, motivo text, original text, atual text,
  person bigint, org bigint, t_at bigint, t_tp1 bigint, t_tp3 bigint, t_tp4 bigint
) ON COMMIT DROP;

INSERT INTO pl VALUES
  (94307,'16/11/2026 13:45','enzo.camargos','Augustus Rivas','E-mail','Mangels','Palma Recchia Gibeli','Consultora de RH','Indústria','https://www.linkedin.com/in/palma-recchia-gibeli-3065277','A empresa é uma empresa relevante no setor industrial no segmento de peças para automóveis com um grande potencial de processos que necessitam de integração e automação','20/11/2026 10:00','20/11/2026 10:00',67902,15151,160032,160029,160030,160031),
  (94308,'16/11/2026 13:53','joao.nascimento','Sophia Labadessa','WhatsApp','Plaszom Embalagens','Patricia Ronsani','Coordenadora','Indústria','https://www.linkedin.com/in/patricia-ronsani-46b1a8174','A empresa figura entre as maiores fabricantes de embalagens e recipientes no Brasil. No meio da indústria, existem dores relacionadas a otimização de processos. Os contatos oferecidos eram promissores em termos de resposta.','25/11/2026 14:00','25/11/2026 14:00',67903,20209,160042,160039,160040,160041),
  (94309,'16/11/2026 14:14','mariana.altali','Sophia Labadessa','WhatsApp','Unitapajós','Rodrigo Clarindo','Supervisor de operações','Logística','https://www.linkedin.com/in/rodrigocalmeida/','A empresa tem o intuito de contribuir para o desenvolvimento logístico do agronegócio brasileiro por meio do transporte hidroviário. O lead é hoje supervisor de operações da Unitapajós e apresenta muitas contribuições para a empresa na área de engenharia e se mostra uma boa oportunidade de implementar nossas soluções para a empresa.','27/11/2026 14:00','27/11/2026 14:00',67904,20210,160048,160045,160046,160047),
  (94326,'16/11/2026 18:15','yasmin.aguiar','Sophia Labadessa','LinkedIn','YEES','Gustavo Alves','Finanças Corporativas / Relações com Investidores','Financeiro','https://www.linkedin.com/in/gustavoo-alves/','A YEES foi prospectada por atuar no mercado imobiliário como incorporadora e construtora, desenvolvendo empreendimentos em diferentes cidades e administrando projetos que envolvem diversas etapas de planejamento, execução e comercialização. O prospect atua na área de Finanças Corporativas e Relações com Investidores, sendo uma oportunidade interessante para explorar soluções tecnológicas voltadas à consolidação de informações financeiras, automatização de relatórios e desenvolvimento de ferramentas para acompanhamento de indicadores e resultados dos empreendimentos.','25/11/2026 12:00','25/11/2026 12:00',67913,20162,160176,160173,160174,160175),
  (94331,'16/11/2026 19:34','enzo.camargos','Augustus Rivas','LinkedIn','BH Airport','Júlio Cesar Tolentino','Coordenador de Suprimentos e Contratos','Logística','https://www.linkedin.com/in/julio-tolentino-a8659459','A empresa tem um grande potencial e alto volume de processos que podem estar atrelados a gargalos na produtivisade. Além de contatos promissores','18/11/2026 16:30','18/11/2026 16:30',67915,15851,160212,160209,160210,160211),
  (94410,'18/11/2026 13:38','mariana.altali','Leonardo Blanco','LinkedIn','Simbiose','Artur Soares','Diretor de pesquisa e desenvolvimento','Saúde','https://www.linkedin.com/in/artur-soares-49a0b5124/','A empresa tem a inovação como um forte pilar na sua cultura, acredito que está aberta a novas implementações para auxiliar na sua produção, além do lead estar num cargo favorável para garantir a evolução da empresa através da pesquisa.','23/11/2026 09:00','23/11/2026 09:00',30541,13792,160608,160605,160606,160607),
  (94413,'18/11/2026 14:19','mariana.altali','Leonardo Blanco','WhatsApp','Perplan Incorporações','Lucas Verdolini','Gerente de vendas','Real State','https://www.linkedin.com/in/lucas-verdolini-a30b84231/','Grande empresa de incorporação imobiliária com muita experiência no mercado. O lead tem um bom perfil no Linkedin e se mostra interessado nas propostas.','20/11/2026 15:00','20/11/2026 15:00',67977,235,160626,160624,NULL,160625),
  (94436,'19/11/2026 12:10','yasmin.aguiar','Sophia Labadessa','E-mail','SANDECH Engenharia','Tiago Valitutto Duncan de Azevedo','Líder de Inovação','Inovação','https://www.linkedin.com/in/tiago-valitutto-0a1341144/','A SANDECH foi prospectada por sua atuação em projetos industriais multidisciplinares, que envolvem diferentes especialidades de engenharia, equipes e etapas de desenvolvimento. Por possuir uma área dedicada à inovação, a empresa apresenta uma oportunidade interessante para explorar soluções tecnológicas que complementem seus projetos e processos internos. O contato com Tiago, Líder de Inovação, aconteceu por indicação da Marcela e busca entender quais iniciativas tecnológicas estão sendo desenvolvidas atualmente e identificar possibilidades de parceria com a Poli Júnior, especialmente no desenvolvimento de sistemas, plataformas e ferramentas digitais personalizadas que possam agregar valor às operações da empresa.','19/11/2026 13:15','19/11/2026 13:15',57259,18254,160832,NULL,NULL,NULL),
  (94458,'20/11/2026 15:05','enzo.camargos','Leonardo Blanco','LinkedIn','DELP Engenharia Mecânica','Luiz Castro','Tech Lead','Industria','https://www.linkedin.com/in/luiz-castro-a9565066','A empresa é referência na área de engenharia mecânica com diversos processos que podem sofrer gargalos operacionaise de acordo com o prospect eles têm algumas frentes de inovação e tecnologia','20/11/2026 11:40','20/11/2026 11:40',68007,20236,160964,NULL,NULL,NULL),
  (94586,'25/11/2026 08:05','gabriela.batista','Augustus Rivas','LinkedIn','ICL América do Sul','Júlio Miyamoto','Corporate Controller','Industria','https://www.linkedin.com/in/julio-miyamoto-bb255a5b','Porque a ICL é uma empresa líder global no setor de minerais especiais, com atuação em diferentes áreas, como nutrição e fisiologia de plantas, nutrição animal e fornecimento de matérias-primas para a indústria de fertilizantes. Por atuar em diferentes mercados e utilizar inovação tecnológica em suas operações, acho que a empresa pode apresentar oportunidades de melhoria e otimização de processos internos.','26/11/2026 09:30','16/12/2026 11:00',68111,13963,162322,NULL,162320,162321),
  (94607,'25/11/2026 15:00','joao.nascimento','Leonardo Blanco','WhatsApp','Altus Sistemas de Automação','Leonardo Santos','Consultor de Vendas','Logística','https://www.linkedin.com/in/leonardo--santos','A empresa atua no ramo da logística associada à automação de processos e transportes. A operação em grande escala pode abrir oportunidades para a nossa atuação em gargalos pontuais.','07/12/2026 09:30','07/12/2026 09:30',68124,20293,161752,161749,161750,161751),
  (94619,'25/11/2026 21:55','lais.miranda','Sophia Labadessa','WhatsApp','SIL Cabos Elétricos','Augusto Bandeira','Líder de desenvolvimento','Indústria','https://www.linkedin.com/in/augusto-bandeira-a75781211','A empresa é do setor industrial de fabricação de cabos e fios elétricos. Acredito que [texto cortado no registro; completar]','26/11/2026 09:00','26/11/2026 09:00',68130,20295,161843,NULL,NULL,161842),
  (94670,'27/11/2026 17:03','enzo.camargos','Leonardo Blanco','WhatsApp','Italac','Washington Menezes Silva','Coordenador de Operações de TI','Alimentício – Indústria de laticínios','https://br.linkedin.com/in/washington-menezes-silva-57415726','A Italac possui uma operação industrial e logística, com potencial para implementação de soluções tecnológicas voltadas à automação, integração de sistemas, organização de processos e eficiência operacional.','01/12/2026 15:00','01/12/2026 15:00',68169,14107,162226,162224,NULL,162225),
  (94671,'27/11/2026 17:07','gabriela.batista','Leonardo Blanco','WhatsApp','Comgás','Luís Daniel','Gerente de Produtos de Dados','Energia','https://www.linkedin.com/in/ldic','Porque é uma das maiores distribuidoras de gás natural do Brasil e tem presença em diferentes segmentos do mercado. Por trabalhar com uma grande quantidade de dados e informações relacionadas a distribuição, ao consumo e a operação, acho que a empresa pode apresentar oportunidades de inovação e otimização de processos por meio da tecnologia.','02/12/2026 11:00','02/12/2026 11:00',68170,20314,162231,162228,162229,162230),
  (93936,'27/11/2026 17:14','enzo.camargos','Sophia Labadessa',NULL,'IDG Engenharia e Consultoria','Jullierme Carmo',NULL,NULL,'https://www.linkedin.com/in/jullierme','Site desatualizado, talvez o time de TI seja menor ou esteja focado em outros trabalhos.',NULL,'09/12/2026 14:00',67584,20148,162236,NULL,NULL,NULL),
  (94078,'27/11/2026 17:14','enzo.camargos','Sophia Labadessa',NULL,'ESAB South America','Gabriel Silva',NULL,NULL,'https://www.linkedin.com/in/gabrielamorim-supplychain','Muitos perfis bons na empresa e o prospect é coordenador de logística (operacional).',NULL,'10/12/2026 14:00',67707,20160,162237,NULL,NULL,NULL);

-- CN chega pelo nome; troca pelo login do Time.
UPDATE pl SET cn = t.login FROM time_comercial t WHERE t.nome = pl.cn;

-- AT que existe: atualiza com o que veio preenchido.
UPDATE ats a SET
  hunter_login = coalesce(pl.hunter, a.hunter_login),
  user_id = coalesce(a.user_id, (SELECT user_id FROM time_comercial WHERE login = pl.hunter)),
  cn_login = coalesce(pl.cn, a.cn_login),
  canal = coalesce(pl.canal, a.canal),
  empresa = coalesce(pl.empresa, a.empresa),
  prospect = coalesce(pl.prospect, a.prospect),
  cargo = coalesce(pl.cargo, a.cargo),
  setor = coalesce(pl.setor, a.setor),
  linkedin = coalesce(pl.linkedin, a.linkedin),
  motivo_prospeccao = coalesce(pl.motivo, a.motivo_prospeccao),
  pipedrive_person_id = coalesce(pl.person, a.pipedrive_person_id),
  pipedrive_org_id = coalesce(pl.org, a.pipedrive_org_id),
  pipedrive_activity_at_id = coalesce(pl.t_at, a.pipedrive_activity_at_id),
  pipedrive_activity_tp1_id = coalesce(pl.t_tp1, a.pipedrive_activity_tp1_id),
  pipedrive_activity_tp3_id = coalesce(pl.t_tp3, a.pipedrive_activity_tp3_id),
  pipedrive_activity_tp4_id = coalesce(pl.t_tp4, a.pipedrive_activity_tp4_id)
FROM pl
WHERE a.pipedrive_deal_id = pl.card;

-- AT que falta: cria.
INSERT INTO ats (
  hunter_login, user_id, cn_login, canal, empresa, prospect, cargo, setor, linkedin, motivo_prospeccao,
  agendada_original, agendada_atual, pipedrive_deal_id, pipedrive_person_id, pipedrive_org_id,
  pipedrive_activity_at_id, pipedrive_activity_tp1_id, pipedrive_activity_tp3_id,
  pipedrive_activity_tp4_id, origem, registrada_em
)
SELECT pl.hunter, (SELECT user_id FROM time_comercial WHERE login = pl.hunter), pl.cn, pl.canal,
  pl.empresa, pl.prospect, pl.cargo, pl.setor, pl.linkedin, pl.motivo,
  coalesce(pg_temp.ts(pl.original), pg_temp.ts(pl.atual)),
  coalesce(pg_temp.ts(pl.original), pg_temp.ts(pl.atual)),
  pl.card, pl.person, pl.org, pl.t_at, pl.t_tp1, pl.t_tp3, pl.t_tp4,
  'planilha', pg_temp.ts(pl.registrada)
FROM pl
WHERE NOT EXISTS (SELECT 1 FROM ats a WHERE a.pipedrive_deal_id = pl.card);

-- 3. Eventos (aba Histórico) --------------------------------------------------------------------
CREATE TEMP TABLE hist (quando text, card bigint, evento text, anterior text, novo text, motivo text) ON COMMIT DROP;
INSERT INTO hist VALUES
  ('16/11/2026 13:45',94307,'marcada',NULL,'20/11/2026 10:00',NULL),
  ('16/11/2026 13:53',94308,'marcada',NULL,'25/11/2026 14:00',NULL),
  ('16/11/2026 14:14',94309,'marcada',NULL,'27/11/2026 14:00',NULL),
  ('16/11/2026 18:15',94326,'marcada',NULL,'25/11/2026 12:00',NULL),
  ('16/11/2026 19:34',94331,'marcada',NULL,'18/11/2026 16:30',NULL),
  ('18/11/2026 13:38',94410,'marcada',NULL,'23/11/2026 09:00',NULL),
  ('18/11/2026 14:19',94413,'marcada',NULL,'20/11/2026 15:00',NULL),
  ('19/11/2026 12:10',94436,'marcada',NULL,'19/11/2026 13:15',NULL),
  ('20/11/2026 15:05',94458,'marcada',NULL,'20/11/2026 11:40',NULL),
  ('25/11/2026 08:05',94586,'marcada',NULL,'26/11/2026 09:30',NULL),
  ('25/11/2026 15:00',94607,'marcada',NULL,'07/12/2026 09:30',NULL),
  ('25/11/2026 21:55',94619,'marcada',NULL,'26/11/2026 09:00',NULL),
  ('27/11/2026 17:03',94670,'marcada',NULL,'01/12/2026 15:00',NULL),
  ('27/11/2026 17:07',94671,'marcada',NULL,'02/12/2026 11:00',NULL),
  ('27/11/2026 17:14',93936,'remarcada',NULL,'09/12/2026 14:00','O antigo horário tava conflitando'),
  ('27/11/2026 17:14',94078,'remarcada',NULL,'10/12/2026 14:00','No show e viagem do prospect'),
  ('28/11/2026 12:50',94586,'remarcada','26/11/2026 09:30','16/12/2026 11:00','Prospect teve um imprevisto');

-- IDG (93936) e ESAB (94078) não têm horário original nem "marcada" na planilha: entram só
-- com a remarcação (o trigger preenche o horário anterior).

INSERT INTO at_eventos (at_id, evento, ocorrido_em, horario_anterior, horario_novo, motivo, origem, pipedrive_ref)
SELECT a.id, h.evento, pg_temp.ts(h.quando), pg_temp.ts(h.anterior), pg_temp.ts(h.novo), h.motivo,
       'planilha', 'planilha:' || h.card || ':' || h.evento || ':' || h.novo
FROM hist h
JOIN ats a ON a.pipedrive_deal_id = h.card
WHERE NOT EXISTS (   -- o log já tem esse evento (vindo da skill, do app ou do Pipedrive)
  SELECT 1 FROM at_eventos e
  WHERE e.at_id = a.id
    AND (
      (h.evento = 'marcada' AND e.evento = 'marcada')
      OR (h.evento = 'remarcada' AND e.evento = 'remarcada' AND e.horario_novo = pg_temp.ts(h.novo))
    )
)
ON CONFLICT DO NOTHING;

-- Conferência: planilha × plataforma.
SELECT pl.card, a.empresa, a.hunter_login, a.cn_login, a.status,
       to_char(a.agendada_atual AT TIME ZONE 'America/Sao_Paulo', 'DD/MM/YYYY HH24:MI') AS atual_plataforma,
       pl.atual AS atual_planilha,
       (SELECT count(*) FROM at_eventos e WHERE e.at_id = a.id AND e.evento = 'remarcada') AS remarcacoes,
       CASE WHEN to_char(a.agendada_atual AT TIME ZONE 'America/Sao_Paulo', 'DD/MM/YYYY HH24:MI') = pl.atual
            THEN 'ok' ELSE 'DIFERENTE' END AS confere
FROM pl JOIN ats a ON a.pipedrive_deal_id = pl.card
ORDER BY pl.registrada;

COMMIT;
