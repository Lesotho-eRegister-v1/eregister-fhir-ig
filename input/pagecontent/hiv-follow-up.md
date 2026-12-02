This page describes the **HIV follow-up push** of the eRegister build of Lab on FHIR (`1.3.1-SNAPeRegister`). For
each encounter of the Bahmni form **HIV Treatment and Care Follow Up 2026**, it sends the answers of the form's
*Bonolo Health* section to the **Bonolo Health FHIR server** (`labonfhir.lisUrl`) as one transaction Bundle.

Artifacts: the [HIV Follow-up Transaction Bundle](StructureDefinition-hiv-follow-up-bundle.html), the
[Bonolo Health Observation](StructureDefinition-hiv-follow-up-bonolo-observation.html), the
[eRegister CDU Patient](StructureDefinition-eregister-cdu-patient.html) (shared with the
[Prescription Workflow](prescription-workflow.html)), the
[Bonolo client capability statement](CapabilityStatement-labonfhir-bonolo-client.html) and the worked
[example bundle](Bundle-example-hiv-follow-up-bundle.html).

### What sends the data

| Item | Implementation |
|---|---|
| Code | Package `org.openmrs.module.labonfhir.api.hivfollowup`: `HivFollowUpEncounterListener`, `HivFollowUpBundleBuilder`, `BonoloObservationMapper`, `HivFollowUpSender`, `HivFollowUpConfig` (plus `LabServiceRequestMapper` and `MedicationRequestMapper` for the optional orders) |
| Switch | `labonfhir.hivFollowUp.activate = true` **and** `labonfhir.activateFhirPush = true`; takes effect after a module restart |
| Start-up check | Every concept in `labonfhir.hivFollowUp.bonoloGroupConcept` and `labonfhir.hivFollowUp.bonoloFields` must exist and not be retired, and the form name must be set. Otherwise the push stays off and the problems are logged as an error. The lab and prescription pushes are not affected |
| Server | `labonfhir.lisUrl` with its authentication, the same client as the prescription push |
| Trigger | OpenMRS events Encounter CREATED/UPDATED, Obs CREATED/VOIDED and Order CREATED/VOIDED. Each event names one encounter; the encounter is sent **once, 15 seconds after its last event**, rebuilt from the data as saved then. One Bahmni save fires many events (and an edit voids and re-creates each changed obs), so this sends one bundle per save |
| Then | The encounter's Bonolo prescription (INT-01), if it has one, is sent **right after** this bundle, in the same thread, whatever this bundle's outcome. See [Sending order](architecture.html#sending-order-to-the-bonolo-server-eregister-build) |
| Which encounters | Those with obs of the form, recognised by the obs form field path `<form name>.<version>/…` (`labonfhir.hivFollowUp.formName`, default `HIV Treatment and Care Follow Up 2026`). Other encounters are skipped |
| Retries | An invalid or failed send is stored in `failed_task` (type `HIV_FOLLOW_UP`, key = encounter UUID). *Retry Failed Tasks* (every 3600 s) rebuilds it from current data and re-sends it, but only while the push is on and not in dry run. HIV follow-up rows are retried before prescription rows |

### What is sent

`POST {lisUrl}` with one [HIV Follow-up Transaction Bundle](StructureDefinition-hiv-follow-up-bundle.html) per
encounter. Every entry has `fullUrl` = `urn:uuid:<OpenMRS uuid>` and every reference inside the bundle uses those
urn:uuids.

| Resource | Request | Content |
|---|---|---|
| Patient | `POST Patient`, `ifNoneExist=identifier=http://fhir.health.gov.ls/sid/eregister-id\|<id>` | Filtered as for prescriptions ([profile](StructureDefinition-eregister-cdu-patient.html)). The conditional create reuses the patient that INT-01 created, which the server may hold under its own id |
| Encounter | `PUT Encounter/<uuid>` | The form encounter from FHIR2, plus its **visit** (FHIR2 serves visits as Encounter; the form encounter's `partOf` points to it). Identifier `eregister-encounter-uuid` or `eregister-visit-uuid` |
| Practitioner, Location | `PUT <Type>/<uuid>` | Fetched from FHIR2 because something in the bundle refers to them (up to 50 fetched resources). Identifiers `eregister-provider-uuid`, `eregister-location-uuid`, and `eregister-facility-code` for a location with an *IdentifierSourceName* |
| Observation | `PUT Observation/<obs uuid>` | The *Bonolo Health* section (below) |
| ServiceRequest, MedicationRequest, Medication | `PUT <Type>/<uuid>` | **Only with `labonfhir.hivFollowUp.includeOrders = true`** (default `false`): the encounter's lab orders in `labonfhir.orderTestUuids` and its drug orders. Off by default because prescriptions reach Bonolo through INT-01 and lab orders go to the lab system, and because the Bonolo server refuses a MedicationRequest that does not declare `bonolo-medication-request` |

Before sending, every resource loses FHIR2's narrative (it links to the OpenMRS host) and its `meta.versionId` and
`meta.lastUpdated`; FHIR2's encounter/visit tags are kept. Codings without a system get one: concept UUIDs get
`http://health.gov.ls/fhir/CodeSystem/eregister-concept`, and identifier-type codings without a system are dropped
(keeping the type's text). The Bonolo server refuses codings without a system on write.

### The Bonolo Health section as Observations

`BonoloObservationMapper` reads every obs group of concept `labonfhir.hivFollowUp.bonoloGroupConcept` (*Bonolo Health*,
`887d6e74-5bda-4dbc-b011-8debcf16abcf`) recorded through the form in the encounter:

* The group becomes a **parent Observation** with no value; `hasMember` points to its members.
* Each **member** whose concept is in `labonfhir.hivFollowUp.bonoloFields` and **has an answer** becomes an
  Observation, in the configured order. Questions without an answer are not sent; if no configured member has an
  answer, the group is not sent either.
* Common elements ([profile](StructureDefinition-hiv-follow-up-bonolo-observation.html)): id and identifier
  `eregister-obs-uuid` = the obs UUID; `category` = `labonfhir.hivFollowUp.observationCategory` (default
  `social-history`); `code` = the concept (UUID coding plus mapped codings); `subject`; `encounter`; `effectiveDateTime` =
  obs date; `performer` = the encounter's providers.
* `value[x]` by concept datatype: coded → CodeableConcept, text → string, date → dateTime with day precision,
  datetime → dateTime, numeric → Quantity (with the concept's units), Boolean → boolean.

**Edits.** Bahmni voids the old obs and saves a new one. A voided member is re-sent under its own id with status
`entered-in-error` and left out of the parent's `hasMember`; a voided group is re-sent as `entered-in-error` with all
its members. So the server retracts what it was sent before.

#### Fields sent by default

`labonfhir.hivFollowUp.bonoloFields` (comma-separated concept UUIDs, in this order):

| Question (form label) | Concept | Answers |
|---|---|---|
| Type of Visit | `b852cc59-30d0-4ac4-b793-778cb36f2922` | New, Revisit, Restarted |
| Pick-up Locker Type | `c128a7a7-45e9-4313-a49a-75b67b060456` | [Pickup types](ValueSet-bonolo-pickup-types.html) |
| Pick-up District | `79186178-1fed-4645-9d12-bfac0956ac56` | [Pickup districts](ValueSet-bonolo-pickup-districts.html) |
| E-locker Pickup Location Maseru | `cfee8964-e9b0-4a09-8ad7-fb48bd643a46` | [Pickup sites](ValueSet-bonolo-pickup-sites.html) |
| E-locker Pickup Location Mafeteng | `f1e0d69f-130e-41c3-8523-478ed5d889bb` | Pickup sites |
| E-locker Pickup Location Mohales Hoek | `2c3e0e68-4756-48a8-9fb4-6c1a61fd2f1a` | Pickup sites |
| Retail Pharmacy Pickup location Mohales Hoek | `87377aaa-f52a-45fb-90c5-2c3788cc440a` | Pickup sites |
| Retail Pharmacy Pickup location Mafeteng | `96d64908-3423-4c3b-b8a1-c57fac8968bd` | Pickup sites |
| Any known drug allergies (*MDR-TB, Any known drug allergies*) | `0ddc8607-586a-4beb-bd78-c22f45a08054` | Yes, No, Unknown |
| If yes, please specify (the allergy details) | `9e29ee3b-c125-457e-b333-0461db54079a` | Text |

Not sent by default, although they are in the section (published form version 5): *Retail Pharmacy Pickup location
Maseru*, the three *Outreach/Health Post Pickup location* questions, *Next collection date* and *Days till next collection date*. Add a concept UUID to the property to send it.

The defaults in `config.xml` only apply to an instance where the property was never saved. An instance that already
has the property keeps its saved list: add new UUIDs to it there. The field list is read on every send, so a change
takes effect without a restart; the existence check runs only at module start.

#### Questions outside the section

`labonfhir.hivFollowUp.formFields` (comma-separated concept UUIDs) lists other questions of the form to send. Default:
*Return visit date* (`88489023-783b-4021-b7a9-05ca9877bf67`; its fully specified name, which the Observation's code
display carries, is *ART, Follow-up date*), the next clinical visit date. Each answer becomes a
**standalone Observation** (no parent, not in any `hasMember`) with the same common elements; a date has day precision.
A voided answer, or one in a voided group, is re-sent as `entered-in-error`.

They are sent **only when the encounter also has a Bonolo Health section to send**. Every follow-up records a return
visit date, so otherwise every HIV client would be pushed to the Bonolo server, not just Bonolo clients. Empty sends
none.

### Validation and dry run

| Setting | Default | Effect |
|---|---|---|
| `labonfhir.hivFollowUp.validate` | `true` | `POST {lisUrl}/Bundle/$validate` before each send; the issues are logged |
| `labonfhir.hivFollowUp.sendOnValidationError` | `false` | When `false`, a bundle with validation errors is not sent and is recorded in `failed_task` |
| `labonfhir.hivFollowUp.dryRun` | `false` | Build and validate, then write `hiv-follow-up-<encounter>-<time>.json` (and `.validation.json`) instead of POSTing |
| `labonfhir.hivFollowUp.dryRunDirectory` | *(empty)* | Where dry-run files go; empty = `labonfhir/dry-run` in the OpenMRS application data directory |

The Bonolo server's `$validate` only warns about some problems that it refuses on write (codings without a system,
missing profiles). A bundle that validates can still be rejected.

### REST endpoints

These are OpenMRS REST endpoints under `/ws/rest/v1`. They work whether or not the push is switched on.

| Request | Effect |
|---|---|
| `GET /openmrs/ws/rest/v1/labonfhir/hivfollowup/preview?encounter=<uuid>` | The bundle that would be sent, as FHIR JSON, or an OperationOutcome with the reason nothing would be sent. Reads only |
| `POST /openmrs/ws/rest/v1/labonfhir/hivfollowup/dryrun?encounter=<uuid>` | Builds, validates (if enabled) and writes the bundle and the outcome to the dry-run directory. Never POSTs the bundle. Returns an OperationOutcome naming the file and listing the validation issues |
| `POST /openmrs/ws/rest/v1/labonfhir/hivfollowup/send?encounter=<uuid>` | Builds, validates and POSTs the bundle now. Returns the server's transaction response, or an OperationOutcome if it was not sent |

### Checking what was sent

**In the log.** A send that fails, or a bundle that `$validate` rejects, is logged as an error and stored in
`failed_task`. A successful send ("Sent HIV follow-up bundle of encounter …") and a skipped one ("… not sent: <reason>")
are logged at **INFO**. An instance that logs only warnings and errors shows nothing for them: set the level of
`org.openmrs.module.labonfhir` to INFO to see them. The prescription push (INT-01) logs "Published Bonolo prescription …"
and "… not published: <reason>" the same way.

```sql
-- failed or refused sends, most recent first
SELECT id, task_type, task_uuid AS encounter_or_order, error, date_created, date_changed
FROM failed_task WHERE voided = 0 ORDER BY id DESC LIMIT 20;
```

**What the module sends for a patient, from the OpenMRS database.** It follows the module's rules (the Bonolo Health
group, its members listed in `bonoloFields`, the questions in `formFields`), so it lists the Observations of every
encounter of the form, with the id each has on the server. Replace `<eRegister ID>`.

```sql
SELECT e.uuid AS encounter, e.encounter_datetime, o.uuid AS observation_id,
       CASE WHEN c.concept_id = bg.concept_id THEN 'parent'
            WHEN g.concept_id = bg.concept_id THEN 'member' ELSE 'standalone' END AS kind,
       cn.name AS question,
       COALESCE(acn.name, o.value_text, DATE_FORMAT(o.value_datetime, '%Y-%m-%d'), o.value_numeric) AS answer,
       IF(o.voided = 1 OR g.voided = 1, 'entered-in-error', 'final') AS status
FROM obs o
JOIN encounter e ON e.encounter_id = o.encounter_id
JOIN concept c ON c.concept_id = o.concept_id
JOIN concept bg ON bg.uuid = '887d6e74-5bda-4dbc-b011-8debcf16abcf'          -- Bonolo Health group
LEFT JOIN obs g ON g.obs_id = o.obs_group_id
LEFT JOIN concept_name cn  ON cn.concept_id = o.concept_id  AND cn.locale = 'en'  AND cn.concept_name_type = 'FULLY_SPECIFIED'  AND cn.voided = 0
LEFT JOIN concept_name acn ON acn.concept_id = o.value_coded AND acn.locale = 'en' AND acn.concept_name_type = 'FULLY_SPECIFIED' AND acn.voided = 0
JOIN patient_identifier pi ON pi.patient_id = e.patient_id AND pi.voided = 0 AND pi.identifier = '<eRegister ID>'
WHERE e.voided = 0
  AND o.form_namespace_and_path LIKE 'Bahmni^HIV Treatment and Care Follow Up 2026.%'
  AND (c.concept_id = bg.concept_id
       OR (g.concept_id = bg.concept_id AND FIND_IN_SET(c.uuid,
             (SELECT property_value FROM global_property WHERE property = 'labonfhir.hivFollowUp.bonoloFields')))
       OR FIND_IN_SET(c.uuid, COALESCE(
             (SELECT property_value FROM global_property WHERE property = 'labonfhir.hivFollowUp.formFields'),
             '88489023-783b-4021-b7a9-05ca9877bf67')))
ORDER BY e.encounter_datetime DESC, FIELD(kind, 'parent', 'member', 'standalone'), o.obs_id;
```

It lists what the module *would* send; whether it did is in the log and `failed_task` (above) or on the server (below).
The [preview endpoint](#rest-endpoints) shows the whole bundle of one encounter.

**What the server holds.** Search `{lisUrl}` with the module's credentials (`Accept: application/fhir+json`). The
Patient has an id the server assigned, so it is found by its eRegister ID; Encounters and Observations are stored under
their OpenMRS UUIDs. Encode `|` as `%7C` and a `/` in the eRegister ID as `%2F`.

| Question | Search |
|---|---|
| The patient (and the server's Patient id) | `GET Patient?identifier=http://fhir.health.gov.ls/sid/eregister-id%7C<eRegister ID>` |
| All the patient's Observations | `GET Observation?subject:Patient.identifier=http://fhir.health.gov.ls/sid/eregister-id%7C<eRegister ID>&_sort=-date`, or, if the server does not allow chaining, `GET Observation?subject=Patient/<server Patient id>&_sort=-date` |
| The Observations of one encounter | `GET Observation?encounter=Encounter/<encounter UUID>` |
| A Bonolo Health group with its members | `GET Observation?_id=<group obs UUID>&_include=Observation:has-member` |
| One Observation | `GET Observation/<obs UUID>`, or `GET Observation?identifier=http://fhir.health.gov.ls/sid/eregister-obs-uuid%7C<obs UUID>` |

### Configuration

| Global property | Default |
|---|---|
| `labonfhir.hivFollowUp.activate` | `false` |
| `labonfhir.hivFollowUp.formName` | `HIV Treatment and Care Follow Up 2026` |
| `labonfhir.hivFollowUp.bonoloGroupConcept` | `887d6e74-5bda-4dbc-b011-8debcf16abcf` |
| `labonfhir.hivFollowUp.bonoloFields` | The ten concepts above |
| `labonfhir.hivFollowUp.formFields` | `88489023-783b-4021-b7a9-05ca9877bf67` (Return visit date) |
| `labonfhir.hivFollowUp.observationCategory` | `http://terminology.hl7.org/CodeSystem/observation-category\|social-history` |
| `labonfhir.hivFollowUp.includeOrders` | `false` |
| `labonfhir.hivFollowUp.validate` / `sendOnValidationError` | `true` / `false` |
| `labonfhir.hivFollowUp.dryRun` / `dryRunDirectory` | `false` / *(empty)* |
| `labonfhir.identifierSystemBase` | `http://fhir.health.gov.ls/sid/` (a liquibase changeset moves the old default `http://health.gov.ls/fhir/identifier/` to it) |
