# Publicar o PowerCouple na App Store (passo a passo)

## 1. Conta (uma vez)
- **Apple Developer Program:** US$99 por ano em developer.apple.com/programs. Use seu nome ou uma empresa. Se você tiver menos de 18 anos, a conta precisa ser de um responsável.
- No App Store Connect, preencha **Agreements → Paid Apps**, com dados bancários e impostos (W-8BEN se você não for residente fiscal nos EUA).

## 2. Identificadores
No developer.apple.com, em Certificates, IDs & Profiles:
- **App ID** `app.powercouple`, com HealthKit, iCloud (CloudKit) e Push Notifications.
- **iCloud container** `iCloud.app.powercouple`.

Se o `app.powercouple` já existir, troque por `com.monicamacaes.lockin` em `project.yml`, no `Store.proID` e no `CrewService`.

## 3. Assinatura e cupom MONICA
- **App Store Connect → seu app → Subscriptions:** crie o grupo "PowerCouple Pro" e o produto `app.powercouple.pro.monthly`, por US$19.99 mensal.
- **Subscriptions → Offer Codes → Create:**
  - tipo **Free**, duração de 1 mês (ou até 12 meses);
  - **Custom code = `MONICA`**;
  - limite de usos, por exemplo 1000.
- **Grupos de app (App Groups):** crie `group.app.powercouple` e marque no app e no widget, pra o widget ler os dados.
- ⚠️ **Por que não Stripe:** a Apple exige compra dentro do app (In-App Purchase) para recursos digitais. Um app com Stripe pra liberar o Pro é **rejeitado** (regra 3.1.1). O Stripe só vale se no futuro você vender algo físico ou fora do app, como coaching presencial.

## 4. Privacidade (App Privacy no App Store Connect)
- **Fitness:** vinculado ao usuário, funcionalidade do app, sem rastreamento.
- **Name:** vinculado ao usuário, funcionalidade do app.
- **Other User Content (mensagens):** vinculado ao usuário, funcionalidade do app.
- **Tracking:** NÃO. O app não usa ATT nem SDK de análise.
- **Privacy Policy URL:** https://powercouple.vercel.app/legal/privacy
- **Terms (EULA):** https://powercouple.vercel.app/legal/terms

## 5. Classificação etária
Questionário: **User-generated content = Yes** (chat do grupo), Medical = No e todo o resto None. O resultado deve dar **13+**.

## 6. Notas para o revisor (cole em App Review Information)
> PowerCouple reads workouts from Apple Health (read-only). To test without Health data, skip "Connect Apple Health"; challenges and plan still render. Crews use CloudKit sharing: tap Crew › Create invite link. Messages can be reported (context menu › Report, which e-mails safety@) and senders blocked. Account deletion: Me › Delete my account and data. Pro is an auto-renewable subscription; use the sandbox, or redeem the offer code we created for review.

## 7. Checklist do que a Apple costuma reprovar (já resolvido no código)
- ✅ 1.2 Conteúdo de usuários: denunciar, bloquear e filtro no chat; termos que proíbem abuso.
- ✅ 2.1 Funciona sem login e sem dados do Health.
- ✅ 3.1.1 Pagamento só por In-App Purchase, com botão Restore.
- ✅ 3.1.2 A tela de assinatura mostra preço, período, renovação automática e links de Termos e Privacidade.
- ✅ 5.1.1 Textos explicando HealthKit; o app só pede o Health depois de explicar por quê.
- ✅ 5.1.1(v) Apagar conta dentro do app.
- ✅ 5.1.2 Sem rastreamento; Privacy Manifest (`PrivacyInfo.xcprivacy`).
- ✅ 13+ com age gate; menores de 13 veem uma tela de "volte depois".
- ✅ Ícone de 1024×1024 sem transparência (`Assets.xcassets/AppIcon`).
- ✅ Screenshots de 6,9" e 6,5": **falta tirar** no simulador.

## 8. Enviar
No Xcode: **Product → Archive → Distribute App → App Store Connect**. Depois teste no **TestFlight** com o seu namorado e envie pra revisão.

## Segurança
- Não existe servidor nem banco do PowerCouple, então não há base pra vazar.
- Os dados de grupo ficam no iCloud de quem criou o grupo, protegidos pelo Apple ID.
- O chat bloqueia telefone e e-mail.
- Nenhuma chave secreta no app. Se um dia usar Stripe ou IA, a chave fica num servidor, nunca no app.

## CloudKit (comunidade)
No CloudKit Console (icloud.developer.apple.com), no container `iCloud.app.powercouple`:
- Rode o app uma vez em Development: os tipos `Member`, `Message` e `Entry` são criados sozinhos.
- Em **Indexes**, marque `challenge` como Queryable e `progress` como Sortable no tipo `Entry`.
- Clique em **Deploy Schema Changes to Production** antes de enviar pra revisão.

## Versão web (Vercel)
1. Na Vercel, abra o projeto **powercouple** → **Storage → Create Database → Blob** → **Private** → **Connect**. É onde os grupos ficam salvos.
2. Clique em **Redeploy**. O app web fica em `https://SEU-PROJETO.vercel.app/app`.
3. **Stripe**, só para a web e opcional:
   - crie um produto de US$19.99 mensal e copie o **Price ID**;
   - em **Developers → Webhooks**, adicione `https://SEU-PROJETO.vercel.app/api/stripe-webhook` com os eventos `checkout.session.completed`, `customer.subscription.updated` e `customer.subscription.deleted`;
   - na Vercel → Settings → Environment Variables, coloque `STRIPE_SECRET_KEY`, `STRIPE_PRICE_ID` e `STRIPE_WEBHOOK_SECRET`;
   - em **Products → Coupons**, crie um cupom 100% e um **Promotion code** `MONICA`.
4. ⚠️ No app de iPhone, **não** coloque link nem botão pro checkout da web, porque a Apple rejeita (regra 3.1.1). Cada um paga onde usa.
