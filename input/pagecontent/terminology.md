### Resource ids

Every FHIR id served by FHIR2 is the **OpenMRS UUID** of the underlying row (patient, encounter, obs, order, provider, location…).
Lab on FHIR relies on this: its transaction uses `PUT <type>/<uuid>`, so the LIS stores the same ids.

### Identifier systems

| System | Used on | Meaning |
|---|---|---|
| `http://fhir.openmrs.org/ext/task/identifier` | `Task.identifier` | The Task's OpenMRS UUID. Lab on FHIR searches the LIS with `identifier=<system>|` to find Tasks that came from OpenMRS. See [NamingSystem](NamingSystem-openmrs-task-identifier.html) |
| `http://openelis-global.org/pat_nationalId` (default of `labonfhir.lisIdentifierSystem.url`) | `Patient.identifier` | Registered by Lab on FHIR at startup as the FHIR system for patient identifier type `labonfhir.openmrsPatientIdentifier.uuid`. See [NamingSystem](NamingSystem-openlis-patient-identifier.html) |
| Rows of the FHIR2 table `fhir_patient_identifier_system` | `Patient.identifier` | Any other identifier type mapped to a FHIR system by the implementation. Unmapped types are sent without a system |
| *(no system)* | `Patient.identifier` | **Live:** every patient identifier is served without a `system`. The type is identified by `type.coding.code` (identifier-type UUID) and `type.text`: *Patient Identifier* (`81433852-3f10-11e4-adec-0800271c1b75`, use `official`), *HIV Program ID* (`5c1e8ae2-33c6-11e8-8236-0242ac110002`), *File Number* (`d2084c23-edae-4b0f-98a2-cbcdb6708294`), *National ID* (`0d2ac572-8de3-46c8-9976-1f78899c599f`). The OpenLIS system above is never applied ([Findings](findings.html) L7). Search with `identifier=<value>` |
| `ServiceReq_id`, `Facility_name`, `Facility_code` | `ServiceRequest.identifier` | Customised FHIR2. Label systems, not URIs ([Findings](findings.html) F2) |
| `eRegister Lab order number` | `ServiceRequest.requisition` | Customised FHIR2. eRegister lab order number. Not a valid uri ([Findings](findings.html) F1) |
| `http://fhir.openmrs.org/ext/provider/identifier` | `Practitioner.identifier` | OpenMRS provider identifier |
| `http://fhir.openmrs.org/ext/user/identifier` | `Practitioner.identifier` | OpenMRS username, for practitioners backed by a user |

### Code systems

Checked against live resources on 2026-11-18 unless marked *not observed*.

| System | Where it appears | Notes |
|---|---|---|
| *(no system)*, code = concept UUID | Every `CodeableConcept` built from an OpenMRS concept | FHIR2 always includes the concept UUID as a coding without a system |
| Concept-source URLs in the FHIR2 table `fhir_concept_source`, e.g. `http://loinc.org`, `http://snomed.info/sct`, CIEL | Additional codings, one per concept mapping | A mapping only appears when its concept source has a row in `fhir_concept_source` |
| `http://fhir.openmrs.org/ext/encounter-tag` | `Encounter.meta.tag` | `encounter` or `visit`. See [CodeSystem](CodeSystem-openmrs-encounter-tag.html) |
| `http://fhir.openmrs.org/ext/location-tag` | `Location.meta.tag` | OpenMRS location tags (e.g. *Login Location*) |
| `http://fhir.openmrs.org/code-system/encounter-type` | `Encounter.type` for encounters | Encounter type UUIDs (lab orders: *Consultation* `81852aee-3f10-11e4-adec-0800271c1b75`) |
| `http://fhir.openmrs.org/code-system/visit-type` | `Encounter.type` for visits | Visit type UUIDs (*not observed*) |
| `https://openconceptlab.org/orgs/CIEL/sources/CIEL` | Concept mappings | CIEL codes (e.g. `162240` ART regimen, `856` viral load) |
| `http://terminology.hl7.org/CodeSystem/v2-0074` | `DiagnosticReport.category` | `LAB` on every lab report |
| `http://terminology.hl7.org/CodeSystem/observation-category` | `Observation.category` | Derived from the concept class (table `fhir_observation_category_map`). **Live:** many observations have no category (e.g. all imported lab results) |
| `http://health.gov.ls/laboratory-services/` (trailing slash) | Order, specimen, result and supporting-observation codings served by FHIR2 | Lesotho DISA codes from the `LSMOH DISA` concept source. This is the form on the wire for every DISA coding FHIR2 serves. See [CodeSystem](CodeSystem-lsmoh-disa-lab-services.html) |
| `http://health.gov.ls/laboratory-services` (no slash) | Lab on FHIR's send-time codings (`CTREA`, `PTREA`, `PVLD`, `FCD4`, `LCD4`) | Exists only in the outgoing transaction. See the slash issue on [Findings](findings.html) L1 |

### Extension URLs emitted by FHIR2 1.9.0

These URLs are defined as constants in the FHIR2 module. This guide lists them so receivers know what to expect. They are not profiled here because their exact structure was not verified against live resources.

| URL | Purpose |
|---|---|
| `http://fhir.openmrs.org/ext/address` | Extra OpenMRS address fields on Patient/Person/Location addresses |
| `http://fhir.openmrs.org/ext/name` | Extra OpenMRS name fields |
| `http://fhir.openmrs.org/ext/patient/identifier#location` | The location where a patient identifier was issued |
| `http://fhir.openmrs.org/ext/obs-location-value` | Location-valued observations |
| `http://fhir.openmrs.org/ext/obs/interpretations` | Observation interpretation |
| `http://fhir.openmrs.org/ext/obs/reference-range` | Observation reference ranges |
| `http://fhir.openmrs.org/ext/non-coded-condition` | Free-text (non-coded) conditions |
| `http://fhir.openmrs.org/ext/medicine` | Medicine details on Medication |
| `http://fhir.openmrs.org/ext/group/description` | Cohort description on Group |

### Lab on FHIR value sets

* [Lab order test codes](ValueSet-lab-order-test-codes.html): codes on `ServiceRequest.code`, `DiagnosticReport.code` and `Task.output.type` (observed).
* [Lab order supporting-information codes](ValueSet-lab-order-supporting-info-codes.html): codes on the observations referenced from `ServiceRequest.supportingInfo` (observed).
* [Send-time supporting-information codes](ValueSet-labonfhir-supporting-info-codes.html): DISA codes Lab on FHIR adds while sending (`CTREA`, `PTREA`, `PVLD`, `FCD4`, `LCD4`; from code analysis).
* [Viral-load trigger codes](ValueSet-labonfhir-viral-load-trigger-codes.html): result codes that make Lab on FHIR derive the Lesotho viral-load observations.

### Bonolo Health pushes

The [Prescription Workflow](prescription-workflow.html) and the [HIV Follow-up Push](hiv-follow-up.html) send to the
Bonolo Health FHIR server, which requires a URI `system` on every identifier and coding. Identifier systems live under
`labonfhir.identifierSystemBase` (default `http://fhir.health.gov.ls/sid/`, the Bonolo Health CDU IG's namespace).

#### Identifier systems

| System | Used on | Meaning | Defined by |
|---|---|---|---|
| `http://fhir.health.gov.ls/sid/eregister-id` | `Patient.identifier` | *Patient Identifier* (`81433852-…`), the eRegister ID. Also the `ifNoneExist` key of every Patient sent | Bonolo CDU IG |
| `http://fhir.health.gov.ls/sid/national-id` | `Patient.identifier` | *National ID* (`0d2ac572-…`) | Bonolo CDU IG |
| `http://fhir.health.gov.ls/sid/hiv-program-id` | `Patient.identifier` | *HIV Program ID* (`5c1e8ae2-…`) | Bonolo CDU IG |
| `http://fhir.health.gov.ls/sid/eregister-new-hiv-program-id` | `Patient.identifier` | *New HIV Program ID* (`d778362c-…`). Separate because the Bonolo patient profile allows one hiv-program-id. [NamingSystem](NamingSystem-eregister-new-hiv-program-id.html) | eRegister |
| `http://fhir.health.gov.ls/sid/eregister-order-uuid` | `MedicationRequest.identifier`, `ServiceRequest.identifier` | OpenMRS order UUID; the `ifNoneExist` key of INT-01 MedicationRequests | Bonolo CDU IG |
| `http://fhir.health.gov.ls/sid/cdu-fulfilment-task` | `Task.identifier` | CDU fulfilment task; value = the drug order UUID | Bonolo CDU IG |
| `http://fhir.health.gov.ls/sid/dhis2-org-unit` | `Organization.identifier` on the Bonolo server | Facility and CDU codes eRegister searches for | Bonolo CDU IG |
| `http://fhir.health.gov.ls/sid/pickup-point-code` | `Location.identifier` on the Bonolo server | Collect & Go pickup-point codes eRegister searches for | Bonolo CDU IG |
| `http://fhir.health.gov.ls/sid/eregister-obs-uuid` | `Observation.identifier` | OpenMRS obs UUID. [NamingSystem](NamingSystem-eregister-obs-uuid.html) | eRegister |
| `http://fhir.health.gov.ls/sid/eregister-encounter-uuid`, `…/eregister-visit-uuid` | `Encounter.identifier` | OpenMRS encounter or visit UUID. NamingSystems: [encounter](NamingSystem-eregister-encounter-uuid.html), [visit](NamingSystem-eregister-visit-uuid.html) | eRegister |
| `http://fhir.health.gov.ls/sid/eregister-provider-uuid` | `Practitioner.identifier` | OpenMRS provider UUID. [NamingSystem](NamingSystem-eregister-provider-uuid.html) | eRegister |
| `http://fhir.health.gov.ls/sid/eregister-location-uuid`, `…/eregister-facility-code` | `Location.identifier` | OpenMRS location UUID; *IdentifierSourceName* facility code. NamingSystems: [location](NamingSystem-eregister-location-uuid.html), [facility code](NamingSystem-eregister-facility-code.html) | eRegister |
| `http://fhir.health.gov.ls/sid/eregister-order-number`, `…/eregister-lab-order-number`, `…/eregister-drug-uuid` | ServiceRequest, MedicationRequest, Medication | Only with `labonfhir.hivFollowUp.includeOrders`. NamingSystems: [order number](NamingSystem-eregister-order-number.html), [lab order number](NamingSystem-eregister-lab-order-number.html), [drug UUID](NamingSystem-eregister-drug-uuid.html) | eRegister |

Before 2026-11-24 the module default base was `http://health.gov.ls/fhir/identifier/`; a liquibase changeset replaces
that old default with the new one (a value set by an administrator is left alone).

#### Code systems and extensions

| URL | Where | Notes |
|---|---|---|
| `http://health.gov.ls/fhir/CodeSystem/eregister-concept` | Concept UUID codings in the HIV follow-up bundle (and any system-less coding the pushes send) | FHIR2 sends concept UUIDs without a system; the pushes add this one. Still to be confirmed by the MoH. [CodeSystem fragment](CodeSystem-eregister-concept.html) |
| `http://fhir.health.gov.ls/bonolo-cdu/CodeSystem/art-regimen` | `MedicationRequest.medicationCodeableConcept` (INT-01) | Bonolo regimen codes (`1j`, `4j`, …), from the regimen answer's prefix |
| `http://fhir.health.gov.ls/bonolo-cdu/CodeSystem/cdu-programme` | `MedicationRequest.category` (INT-01) | Always `ART` |
| `http://hl7.org/fhir/CodeSystem/task-code` | `Task.code` (INT-01) | Always `fulfill` |
| `http://fhir.health.gov.ls/bonolo-cdu/StructureDefinition/pickup-point`, `…/requested-pickup-date`, `…/originating-facility` | `MedicationRequest.extension` (INT-01) | Bonolo CDU IG extensions |

Value sets of the *Bonolo Health* section: [pickup questions](ValueSet-bonolo-pickup-questions.html),
[pickup sites](ValueSet-bonolo-pickup-sites.html), [pickup types](ValueSet-bonolo-pickup-types.html),
[pickup districts](ValueSet-bonolo-pickup-districts.html).
