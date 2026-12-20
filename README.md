<p align="center"><img src="assets/dovy-crm-logo-readme.png" alt="Dovy CRM" width="520"></p>

# Dovy CRM

A small sales CRM for several products, written in [Dovy](https://dovy.cc) and
kept in an embedded [Dovy-DB](https://github.com/nassimus26/dovy/tree/main/db) database. It
runs on your own computer, serves its page on `http://127.0.0.1:8411`, and can
send prospecting emails through Amazon SES.

- **Products**: each product has its own pipeline, email templates, sender
  address, SES settings and daily sending limit.
- **Companies, contacts, deals**: a deal is one product offered to one
  company, with a stage, a next step and a next date.
- **Templates** with placeholders `{Prénom} {Nom} {Entreprise} {Produit} {Lien} {Expéditeur} {Source}` ({Lien} lists every presentation link of the product, one per line), and a signature per product (name, links, legal notice) added to every email, so templates do not repeat it;
  sending refuses a message that still holds `[...]` blanks to fill in.
- **Activity log** of every email sent or marked as sent.

Dovy CRM is the first real project built with Dovy: see it on
[dovy.cc](https://dovy.cc/), under "Used by". The language, its compiler and
Dovy-DB are at [github.com/nassimus26/dovy](https://github.com/nassimus26/dovy).

## Build and run

The quickest way: `./run.sh` builds the Dovy compiler from `../dovy`, builds Dovy CRM and starts it (`./run.sh --import FILE` loads a JSON file first; other options such as `--allow-sending` are passed on).

Dovy CRM uses a checkout of Dovy beside it (`../dovy`) until Dovy-DB is
published as packages.

```sh
git clone https://github.com/nassimus26/dovy ../dovy
dovy build --release
./target/release/dovy_crm import examples/sample.json   # optional: invented example data
./target/release/dovy_crm                               # http://127.0.0.1:8411
```

Options: `--port 8411`, `--data DIR` (default `data/`, never committed),
`--allow-sending`.

**Nothing is sent unless you start it with `--allow-sending`.** Without it the
page lets you copy each email into your own mailbox and press *Mark as sent*.

The server listens on 127.0.0.1 only. Every change must carry the header
`x-dovy-crm: 1`, so another web page open in your browser cannot change your
data or send email through it.

## Sending through Amazon SES

1. **Verify the domain** in the SES console (Configuration > Identities >
   Create identity > Domain), in the region you will send from (for example
   `eu-west-3`, Paris). Add the three DKIM CNAME records it gives you to the
   domain's DNS. Add an SPF record that includes `amazonses.com` and a DMARC
   record (`v=DMARC1; p=none; rua=mailto:...` to start).
2. **Keep each product separate**: give each product its own identity and its
   own configuration set (for example `myproduct-outreach`), so the bounces
   and complaints of one product never harm another product's sending.
3. **Configuration set**: turn on the account-level suppression list for
   bounces and complaints, and add an event destination that alerts you to
   bounces and complaints.
4. **Leave the sandbox**: a new SES account can only send to verified
   addresses. Ask for production access (Account dashboard > Request
   production access) and describe the use: a few personal B2B emails a day,
   with an opt-out in each.
5. **Credentials**: create an IAM user or role whose policy allows only
   `ses:SendEmail` on that identity and configuration set. Dovy CRM reads
   `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` and `AWS_SESSION_TOKEN`, or
   else the profile named on the product from `~/.aws/credentials`.
6. In the page, under **Products**, set the sender address and name, the SES
   region, the configuration set, the AWS profile, your own test address and
   the daily limit (0 means no limit of Dovy CRM's own; SES still applies
   your account's quota: 200 a day in the sandbox).

Before each email, Dovy CRM refuses to send when the contact opted out, the
address already got an email today, the product's daily limit is reached, or
blanks remain. Each email carries `Reply-To` and a `List-Unsubscribe` header.

To try sending without SES, run the stand-in:

```sh
dovy run tools/fake_ses.dovy &
DOVY_CRM_SES_ENDPOINT=http://127.0.0.1:9911 AWS_ACCESS_KEY_ID=x AWS_SECRET_ACCESS_KEY=y \
  ./target/release/dovy_crm --allow-sending --data /tmp/try
```

## STOP replies

Every email carries a STOP line and a `List-Unsubscribe` header, and no email or campaign goes to a contact marked as opted out. The CRM also reads the replies itself, so nobody has to mark them by hand. Write the mailbox the emails are sent from in `~/.config/dovy-crm/imap` (keep it to yourself: `chmod 600`):

```
host = ssl0.ovh.net
port = 993
user = contact@example.com
password = ...
```

Every 5 minutes, and on `POST /api/inbox/check`, the CRM opens the mailbox read-only over IMAP; nothing is marked as read, moved or deleted. When a reply's subject is STOP, or one of the first lines the person wrote (above the quoted email) asks to stop or refuses (STOP, unsubscribe, désinscrire, ne plus recevoir, not interested, pas intéressé, non merci…), the CRM opts out the contact who sent it. That is the same address, or else the one contact of that domain whose address or surname is part of it (`alice.martin@` for `alice@`). It logs an "Opt-out" activity on the deal. Only that person is opted out. The deal moves to "Do not contact" only when nobody else at the company can still be written to. A STOP that matches no contact is listed under `unmatched` in `prefs/inbox`, to be checked by hand.

The same look catches bounces that Amazon SES's suppression list misses, when a server accepts the email and refuses it later by email. A message from a mail system (mailer-daemon, postmaster) whose subject says the email was not delivered (Undeliverable, Delivery Status Notification, Non remis, Returned mail…) marks every contact whose address it names as `bounced`, so no email goes to that address again. An out-of-office reply relayed by the mail system has no such subject and is left alone.

## Prospecting in France and the EU

The CNIL allows B2B prospecting email to a professional address without prior
consent when the message relates to the person's job. Each email must name the
sender, say where the address came from (GDPR article 14) and offer a simple
way to refuse further emails; honour a refusal at once (mark the contact
*Opted out*). Keep a prospect's data no longer than three years after the last
contact.

## Data import format

`dovy-crm import FILE` reads one JSON object with the arrays `products`,
`companies`, `contacts`, `deals` and `templates`; see
[examples/sample.json](examples/sample.json). A deal's id is
`PRODUCT--COMPANY`.

## Licence

MIT or Apache-2.0, at your choice.
