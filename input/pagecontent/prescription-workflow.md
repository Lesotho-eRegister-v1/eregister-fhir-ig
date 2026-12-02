This page describes how the **eRegister build of Lab on FHIR** (`1.3.1-SNAPeRegister`) publishes Bonolo Health
prescriptions to the **Bonolo Health FHIR server** and reads dispensing back. It follows **INT-01** of the *Bonolo Health
CDU FHIR IG* (canonical `http://fhir.health.gov.ls/bonolo-cdu/`, version 0.3.0), which owns the `bonolo-patient`,
`bonolo-medication-request` and `cdu-fulfilment-task` profiles. That IG is not a dependency of this guide; the profiles
here describe exactly what eRegister puts on the wire.

Artifacts: the [CDU Publication Bundle](StructureDefinition-eregister-cdu-publication-bundle.html) with its
[Patient](StructureDefinition-eregister-cdu-patient.html),
[MedicationRequest](StructureDefinition-eregister-cdu-medication-request.html) and
[Fulfilment Task](StructureDefinition-eregister-cdu-fulfilment-task.html); the
[MedicationDispense](StructureDefinition-bonolo-medication-dispense.html) that eRegister reads back; the
[Bonolo client capability statement](CapabilityStatement-labonfhir-bonolo-client.html); and the worked examples
[publication bundle](Bundle-example-cdu-publication-bundle.html) and
[MedicationDispense](MedicationDispense-example-bonolo-dispense.html).

<div class="stu-note" markdown="1">
**Earlier design withdrawn.** Version 1.1.0 of this guide recorded a draft design of 2026-11-23: one `PUT` bundle per
prescription with Practitioner, Location, Medication, MedicationRequests and three Observations. The Bonolo server
accepts only resources that declare its profiles and only CDU fulfilment Tasks, so the push was built on INT-01
instead. The draft profiles were removed. The old bundle builder is still in the module and the preview endpoint still
uses it (see [Findings](findings.html) P3).
</div>

### Scope

* The [Lab Workflow](lab-workflow.html) is separate: lab orders go to the lab system (`labonfhir.labUrl`), not to the
  Bonolo server.
* Only **ART** drug orders of patients whose latest *Bonolo Health Client* answer is **Yes** are published.
* Target versions: the eRegister **FHIR2 1.9.0-SNAPSHOT** and the eRegister **Lab on FHIR 1.3.1-SNAPeRegister**.
* The [HIV Follow-up Push](hiv-follow-up.html) sends the *Bonolo Health* answers of the follow-up form to the same
  server, as Observations.

### What sends the data

| Item | Implementation |
|---|---|
| Code | Package `org.openmrs.module.labonfhir.api.prescription`: `PrescriptionEncounterListener`, `CduPublicationBuilder`, `BonoloDirectory`, `PrescriptionSender`, `FetchMedicationDispenses` |
| Switch | `labonfhir.activatePrescriptionPush = true` **and** `labonfhir.activateFhirPush = true`; takes effect after a module restart |
| Server | `labonfhir.lisUrl`, with `labonfhir.authType` and `labonfhir.userName` / `labonfhir.password` (Spring bean `labOrderFhirClient`; the name is historical). The client sends resources without FHIR2's HTML narrative |
| Trigger | OpenMRS event **Encounter CREATED or UPDATED** with drug orders. When an order revises or discontinues an earlier one, the earlier order's encounter is processed too |
| Order | While the [HIV follow-up push](hiv-follow-up.html) runs, the prescription waits for it: it is sent right after the encounter's HIV follow-up bundle, about 15 s after the save, whatever that bundle's outcome. With the HIV follow-up push off it is sent at once. See [Sending order](architecture.html#sending-order-to-the-bonolo-server-eregister-build) |
| Retries | A failed send is stored in `failed_task` (type `PRESCRIPTION`, key = encounter UUID) and re-sent by *Retry Failed Tasks* (every 3600 s), after the failed HIV follow-up bundles |

### When a prescription is published

`CduPublicationBuilder.build(encounter)` publishes nothing, and logs the reason, unless all of these hold:

| # | Condition | Logged reason when it fails |
|---|---|---|
| 1 | The encounter has drug orders that are not discontinue orders and are not stopped | `no active drug orders in encounter` |
| 2 | The patient's most recent *Bonolo Health Client* answer is *Yes* | `patient is not a Bonolo Health client` |
| 3 | The **same encounter** has *HIVTC, ART Regimen*, *HIVTC, Bonolo Health next collection date* and an answered pickup-point question. Older answers are never used | `waiting for Bonolo answers in the same encounter: …` |
| 4 | The regimen answer's code (before `=`, e.g. `1j` in `1j=TDF-3TC-DTG`) is in the Bonolo `art-regimen` code system | `regimen '…' is not in the Bonolo IG art-regimen list` |
| 5 | At least one drug order is that regimen (same drug combination, ignoring brackets and punctuation) | `no drug order of the encounter is the regimen '…'` |
| 6 | The pickup site has a Collect & Go code in `labonfhir.bonolo.pickupPointCodes` | `pickup site '…' (…) has no Collect & Go code in …` |
| 7 | The facility (parent of the encounter location) has an *IdentifierSourceName* attribute | `facility of encounter location has no IdentifierSourceName code` |
| 8 | The patient has a *Patient Identifier* (the eRegister ID) | `patient has no eRegister ID` |
| 9 | The Bonolo server holds exactly one facility Organization, one CDU Organization and one pickup Location with those codes | Not a skip: the send fails and is retried, so the prescription goes out once the Bonolo side registers them |

### What is sent: one transaction per ART drug order

`POST {lisUrl}` with a [CDU Publication Bundle](StructureDefinition-eregister-cdu-publication-bundle.html). Each
entry is a **conditional create**: `POST` with a `urn:uuid` fullUrl and `ifNoneExist` on its business identifier. The
server assigns the ids.

| Entry | `ifNoneExist` | Content |
|---|---|---|
| Patient | `identifier=http://fhir.health.gov.ls/sid/eregister-id\|<Patient Identifier>` | FHIR2's Patient, filtered ([profile](StructureDefinition-eregister-cdu-patient.html)): only *Patient Identifier*, *National ID*, *HIV Program ID* and *New HIV Program ID*, each with its system; the *Primary Contact* and the *Secondary Contact* (rank 2) as `phone`/`mobile`, each only if it is 8 digits; no person-attribute extensions, `maritalStatus` or `photo`; `meta.profile` = `bonolo-patient` |
| MedicationRequest | `identifier=http://fhir.health.gov.ls/sid/eregister-order-uuid\|<order uuid>` | `status` `active`, `intent` `order`, `category` `cdu-programme#ART`, `medicationCodeableConcept` = `art-regimen#<code>`, `authoredOn`, `requester.display` (clinician's name), `dosageInstruction.patientInstruction` (readable dosing), `dispenseRequest.expectedSupplyDuration` (days); extensions **pickup-point** → `Location/<id>`, **requested-pickup-date** = next collection date, **originating-facility** → `Organization/<id>`; `meta.profile` = `bonolo-medication-request` |
| Task | `identifier=http://fhir.health.gov.ls/sid/cdu-fulfilment-task\|<order uuid>` | `status` `requested`, `intent` `order`, `code` `task-code#fulfill`, `focus` → the MedicationRequest, `for` → the Patient, `requester` → facility Organization, `owner` → CDU Organization; `meta.profile` = `cdu-fulfilment-task` |

No Practitioner, Encounter, Medication or Observation is sent. The facility, CDU and pickup point are master data on
the Bonolo server, referenced by their server ids.

#### Master data on the Bonolo server

`BonoloDirectory` finds them by identifier and caches the answer for the life of the module:

| What | Search | Source of the code |
|---|---|---|
| Facility (`originating-facility`, `Task.requester`) | `Organization?identifier=http://fhir.health.gov.ls/sid/dhis2-org-unit\|<code>` | *IdentifierSourceName* attribute of the encounter location's parent |
| CDU (`Task.owner`) | same | `labonfhir.bonolo.cduOrganization` (default `1-LESOTHO-CDU`) |
| Pickup point (`pickup-point`) | `Location?identifier=http://fhir.health.gov.ls/sid/pickup-point-code\|<code>` | `labonfhir.bonolo.pickupPointCodes`: `<site concept uuid>=<code>` pairs |

The default `labonfhir.bonolo.pickupPointCodes` maps only two sites, the two registered on the Bonolo server on
2026-11-24: *Maseru Mall* = `501` and *Mafeteng HOSP, Mafeteng* = `612`. Prescriptions for any other site are not sent
(condition 6) until its code is added.

#### Pickup point

The *Bonolo Health* section has nine pickup-point questions ([BonoloPickupQuestions](ValueSet-bonolo-pickup-questions.html)).
The question that was answered gives the type and district; its answer is the site
([BonoloPickupSites](ValueSet-bonolo-pickup-sites.html)). The push uses the first answered question and looks up the
site's code.

| Question | Answers (sites) in the dictionary |
|---|---|
| E-locker Pickup Location Maseru | 11 |
| E-locker Pickup Location Mafeteng | 2 |
| E-locker Pickup Location Mohales Hoek | 2 |
| Retail Pharmacy Pickup location Maseru | 25 |
| Retail Pharmacy Pickup location Mafeteng | 3 |
| Retail Pharmacy Pickup location Mohales Hoek | 4 |
| Outreach/Health Post Pickup location Maseru | 17 |
| Outreach/Health Post Pickup location Mafeteng | **0**: answers must be defined before go-live |
| Outreach/Health Post Pickup location Mohales Hoek | **0**: answers must be defined before go-live |

#### ART regimen codes

The module carries the `art-regimen` code system of the Bonolo IG 0.3.0, as read from the Bonolo server on 2026-11-24:
`1j`, `1k`, `1m`, `1n`, `1p`, `1q`, `2c`, `2d`, `2g`, `2i`, `2j`, `2k`, `2l`, `2m`, `2n`, `2o`, `2p`, `2s`, `4g`, `4h`,
`4j`, `4l`, `5f`, `5g`. A new code on the Bonolo side needs a module change.

#### Re-sends and changes

* Sending the same order again is harmless: every entry matches the resource the server already has.
* Because every entry is a conditional **create**, a re-send never **changes** what the server holds. A discontinued or
  revised order is not published at all, and the dispensed re-send carries `status = active` like the first send. See
  [Findings](findings.html) P2.

### What is read back: dispensing

The scheduler task *Bonolo Fetch Medication Dispenses* (`FetchMedicationDispenses`, every 300 s, starts with OpenMRS)
reads the MedicationDispense resources changed since its last run (global property
`labonfhir.prescription.lastDispenseFetch`). When the push is switched off it does nothing. If a run fails, the same
window is read again next time.

| MedicationDispense `status` | Effect in OpenMRS |
|---|---|
| `completed` | Bahmni's *Dispensed* obs (concept `ff0d6d6a-e276-11e4-900f-080027b662ec`, value true, `obsDatetime` = `whenHandedOver`) is saved, linked to the drug order, unless it is already there; the prescription is then re-sent |
| `in-progress` | Logged only: this OpenMRS (before 2.2) has no fulfiller status to store a partial dispense |
| `declined`, `entered-in-error` | Logged only |

The drug order is found from `authorizingPrescription`: the **id** of `MedicationRequest/<id>` is taken as the
OpenMRS order UUID. Under INT-01 the Bonolo server assigns MedicationRequest ids, so a dispense that points to the
server's MedicationRequest is ignored ("not a drug order here") unless the server id equals the order UUID. See
[Findings](findings.html) P1.

Missed pickups are detected on the dispensing side. A feed into the CAG module's `missed_drug_pickup` table is a
possible later project.

### Preview

`GET /openmrs/ws/rest/v1/labonfhir/prescription/preview?encounter=<uuid>` (or `?patient=<uuid>` for the latest
encounter with drug orders) returns a bundle as FHIR JSON, or an OperationOutcome saying why nothing would be sent. It
never sends or saves anything and works whether or not the push is on. It still builds the **withdrawn** design's
bundle, not the INT-01 bundle the push sends ([Findings](findings.html) P3).

### Configuration

| Global property | Default | Purpose |
|---|---|---|
| `labonfhir.activatePrescriptionPush` | `false` | Switches the push and the dispense fetch on (with `labonfhir.activateFhirPush`) |
| `labonfhir.lisUrl` | `http://<lis-host>:<port>/fhir` | The Bonolo FHIR server |
| `labonfhir.bonolo.cduOrganization` | `1-LESOTHO-CDU` | DHIS2 org-unit code of the CDU Organization, owner of the Tasks |
| `labonfhir.bonolo.pickupPointCodes` | Maseru Mall = `501`, Mafeteng HOSP = `612` | Collect & Go code per pickup site |
| `labonfhir.prescription.lastDispenseFetch` | *(set by the scheduler)* | Start of the next MedicationDispense window |

### Configuration and data prerequisites

| # | Action |
|---|---|
| C1 | Register every facility that prescribes, the CDU and every pickup point on the Bonolo server, with the identifiers above |
| C2 | Add a Collect & Go code to `labonfhir.bonolo.pickupPointCodes` for every pickup site in use |
| C3 | Give every facility (parent location) an *IdentifierSourceName* attribute whose value is its DHIS2 org-unit code on the Bonolo server |
| C4 | Define answers for *Outreach/Health Post Pickup location Mafeteng* and *… Mohales Hoek* |
| C5 | Keep `fhir2.personContactPointAttributeTypeUuid` = `c66d5786-60f1-4cdf-8292-77e601c007cb` (*telephoneNumber*, labelled "Primary Contact") |
| C6 | Delete the `fhir_patient_identifier_system` rows with no identifier type left by older Lab on FHIR builds ([Findings](findings.html) L9). The prescription push sets patient identifier systems itself and does not need these rows |

### Accepted risk

Security of the Bonolo server connection (TLS, a credential per client, replacing the default `labonfhir.lisUrl`) was
not a go-live condition: the setup is treated as a test environment. Patient names, ART regimens and pickup locations
together reveal HIV status, so revisit this before real patient data is sent. See [Findings](findings.html) S4.

### Out of scope

* Fixing the Bahmni report *ART-094 Bonolo Health Prescriptions*, which reads only the Maseru e-locker question.
* A missed-pickup feed into the CAG module.
* National or standard drug codes (concept mappings).
* Moving to FHIR2 2.x.
