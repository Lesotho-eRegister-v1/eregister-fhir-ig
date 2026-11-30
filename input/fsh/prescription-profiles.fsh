// ---------------------------------------------------------------------------
// Bonolo prescriptions: INT-01 of the Bonolo Health CDU FHIR IG, as the
// eRegister Lab on FHIR build (1.3.1-SNAPeRegister) sends them
// (CduPublicationBuilder, PrescriptionSender), and the MedicationDispense it
// reads back (FetchMedicationDispenses).
//
// The Bonolo CDU IG (canonical http://fhir.health.gov.ls/bonolo-cdu/) owns the
// bonolo-patient, bonolo-medication-request and cdu-fulfilment-task profiles
// and the extensions used here. It is not a dependency of this guide. These
// profiles describe what eRegister puts on the wire; resources also declare
// the Bonolo profile in meta.profile, which the Bonolo server enforces.
// ---------------------------------------------------------------------------

RuleSet: ImplementedProfile
* ^status = #active
* ^publisher = "Lesotho eRegister Team"
* ^experimental = false

Profile: EregisterCduPatient
Parent: Patient
Id: eregister-cdu-patient
Title: "eRegister CDU Patient"
Description: """
The Patient that eRegister sends to the Bonolo FHIR server, in INT-01 prescriptions and in HIV follow-up bundles. It
starts from FHIR2's Patient, then (`PrescriptionBundleBuilder.filterPatient`, `Patients.conform`): keeps only four
identifier types, each with a system; keeps only the *Primary Contact* and *Secondary Contact* phones; removes the OpenMRS person-attribute
extensions; keeps only names with a family and a given name; drops `maritalStatus` and `photo`; and declares the Bonolo
`bonolo-patient` profile. Always sent as `POST Patient` with `ifNoneExist=identifier=<eregister-id system>|<value>`, so the
server's existing patient is reused.
"""
* insert ImplementedProfile
* meta.profile 1..* MS
* meta.profile ^comment = "Contains http://fhir.health.gov.ls/bonolo-cdu/StructureDefinition/bonolo-patient. The Bonolo server refuses a Patient without it (HAPI-0575)."
* obeys eregister-cdu-patient-profile
* id ^comment = "Not sent: the Bonolo server assigns the id. The entry's fullUrl is urn:uuid:<OpenMRS patient uuid>."
* extension 0..0
* extension ^comment = "The push removes every http://fhir.openmrs.org/ext/person-attribute extension (they include free-text next-of-kin and treatment-supporter details)."
* identifier 1..* MS
* identifier ^slicing.discriminator.type = #value
* identifier ^slicing.discriminator.path = "system"
* identifier ^slicing.rules = #closed
* identifier ^comment = "FHIR2 sends every active identifier. The push keeps only these four types and gives each its system (BonoloConcepts.PATIENT_IDENTIFIER_SYSTEMS)."
* identifier contains eregisterId 1..1 MS and nationalId 0..1 MS and hivProgramId 0..1 MS and newHivProgramId 0..1 MS
* identifier[eregisterId].system = $sid-eregister-id (exactly)
* identifier[eregisterId].value 1..1
* identifier[eregisterId] ^short = "Bahmni Patient Identifier (type 81433852-3f10-11e4-adec-0800271c1b75), e.g. B1011…"
* identifier[eregisterId] ^comment = "Exactly one: Patients.conform keeps the first, preferring use = official. Without it nothing is sent (\"patient has no eRegister ID\")."
* identifier[nationalId].system = $sid-national-id (exactly)
* identifier[nationalId].value 1..1
* identifier[nationalId] ^short = "National ID (type 0d2ac572-8de3-46c8-9976-1f78899c599f)"
* identifier[hivProgramId].system = $sid-hiv-program-id (exactly)
* identifier[hivProgramId].value 1..1
* identifier[hivProgramId] ^short = "HIV Program ID (type 5c1e8ae2-33c6-11e8-8236-0242ac110002)"
* identifier[newHivProgramId].system = $sid-new-hiv-program-id (exactly)
* identifier[newHivProgramId].value 1..1
* identifier[newHivProgramId] ^short = "New HIV Program ID (type d778362c-9d6a-4f97-bb5d-e3ea89580742)"
* identifier[newHivProgramId] ^comment = "Not a Bonolo IG system: the Bonolo profile allows one hiv-program-id, so this type is kept under its own eRegister system and a patient with both stays valid."
* name 1..* MS
* name.family 1..1 MS
* name.given 1..* MS
* name ^comment = "Names without both a family and a given name are dropped."
* gender 1..1 MS
* birthDate MS
* birthDate ^comment = "If OpenMRS marks the birth date as estimated, FHIR2 reduces its precision to the year (over 5 years old) or year and month."
* maritalStatus 0..0
* photo 0..0
* telecom 0..2 MS
* telecom ^short = "Primary Contact (person attribute telephoneNumber), then Secondary Contact (person attribute primaryContact, rank 2); each only if it is 8 digits"
* telecom ^comment = "The Bonolo bonolo-patient profile has not been checked for a second phone. If it allows only one, the server refuses a Patient with a Secondary Contact."
* telecom.system 1..1
* telecom.system = #phone (exactly)
* telecom.use 1..1
* telecom.use = #mobile (exactly)
* telecom.value 1..1
* telecom.rank ^short = "2 on the Secondary Contact; absent on the Primary Contact"
* telecom obeys eregister-phone-1
* address MS
* address ^comment = "Sent as FHIR2 produces it."

Invariant: eregister-cdu-patient-profile
Description: "The Patient declares the Bonolo bonolo-patient profile."
Expression: "meta.profile.where($this = 'http://fhir.health.gov.ls/bonolo-cdu/StructureDefinition/bonolo-patient').exists()"
Severity: #error

Invariant: eregister-phone-1
Description: "Each phone (Primary or Secondary Contact) is an 8-digit Lesotho number."
Expression: "value.matches('^[0-9]{8}$')"
Severity: #error

Profile: EregisterCduMedicationRequest
Parent: MedicationRequest
Id: eregister-cdu-medication-request
Title: "eRegister CDU MedicationRequest"
Description: """
One ART drug order, published for community dispensing (INT-01). Built from the OpenMRS drug order and the *Bonolo Health*
answers recorded **in the same encounter**: the ART regimen (its `1j=…` code), the next pickup date and the pickup site.
Only drug orders whose drug is the recorded regimen are published, one bundle each. Sent as `POST MedicationRequest`
with `ifNoneExist=identifier=<eregister-order-uuid system>|<order uuid>`: a re-send never creates a duplicate, and it
never changes a MedicationRequest the server already holds.
"""
* insert ImplementedProfile
* meta.profile 1..* MS
* meta.profile ^comment = "Contains http://fhir.health.gov.ls/bonolo-cdu/StructureDefinition/bonolo-medication-request."
* obeys eregister-cdu-mr-profile and eregister-cdu-mr-extensions
* id ^comment = "Not sent: the Bonolo server assigns the id. The entry's fullUrl is urn:uuid:<OpenMRS order uuid>."
* extension 3..* MS
* extension ^comment = "Three Bonolo IG extensions: pickup-point (Reference to the pickup Location on the Bonolo server, found by its Collect & Go code), requested-pickup-date (date: the HIVTC, Bonolo Health next collection date answer) and originating-facility (Reference to the facility Organization on the Bonolo server, found by its DHIS2 org-unit code)."
* identifier 1..* MS
* identifier ^slicing.discriminator.type = #value
* identifier ^slicing.discriminator.path = "system"
* identifier ^slicing.rules = #open
* identifier contains orderUuid 1..1 MS
* identifier[orderUuid].system = $sid-order-uuid (exactly)
* identifier[orderUuid].value 1..1
* identifier[orderUuid] ^short = "OpenMRS drug order UUID: the business key used by ifNoneExist"
* status = #active (exactly)
* status ^comment = "Always active as sent. Discontinued orders are not published, and a later re-send does not update a MedicationRequest the server already has (see Findings P2)."
* intent = #order (exactly)
* category 1..1 MS
* category.coding 1..1
* category.coding.system = $cdu-programme (exactly)
* category.coding.code = #ART (exactly)
* medication[x] only CodeableConcept
* medicationCodeableConcept 1..1 MS
* medicationCodeableConcept.coding 1..1
* medicationCodeableConcept.coding.system 1..1
* medicationCodeableConcept.coding.system = $art-regimen (exactly)
* medicationCodeableConcept.coding.code 1..1
* medicationCodeableConcept ^comment = "The regimen code before '=' in the HIVTC, ART Regimen answer (e.g. 1j from 1j=TDF-3TC-DTG), lower case, with the display of the Bonolo art-regimen CodeSystem (IG 0.3.0, 24 codes). A regimen outside that list is not published."
* subject 1..1 MS
* subject ^comment = "urn:uuid of the Patient entry in the same bundle."
* encounter 0..0
* authoredOn 1..1 MS
* authoredOn ^short = "Order activation date"
* requester MS
* requester.reference 0..0
* requester.display 1..1
* requester ^comment = "The ordering clinician's name only (no Practitioner is sent)."
* dosageInstruction 0..1 MS
* dosageInstruction.patientInstruction 1..1 MS
* dosageInstruction.patientInstruction ^comment = "Readable text built from the order (dose, route, frequency, duration) and Bahmni's dosing JSON 'instructions'."
* dispenseRequest MS
* dispenseRequest.expectedSupplyDuration MS
* dispenseRequest.expectedSupplyDuration ^comment = "The order duration in days (UCUM d), when its unit is days, weeks (x7) or months (x30)."

Invariant: eregister-cdu-mr-profile
Description: "The MedicationRequest declares the Bonolo bonolo-medication-request profile."
Expression: "meta.profile.where($this = 'http://fhir.health.gov.ls/bonolo-cdu/StructureDefinition/bonolo-medication-request').exists()"
Severity: #error

Invariant: eregister-cdu-mr-extensions
Description: "The MedicationRequest carries the pickup-point, requested-pickup-date and originating-facility extensions."
Expression: "extension.where(url = 'http://fhir.health.gov.ls/bonolo-cdu/StructureDefinition/pickup-point' and value.ofType(Reference).exists()).exists() and extension.where(url = 'http://fhir.health.gov.ls/bonolo-cdu/StructureDefinition/requested-pickup-date' and value.ofType(date).exists()).exists() and extension.where(url = 'http://fhir.health.gov.ls/bonolo-cdu/StructureDefinition/originating-facility' and value.ofType(Reference).exists()).exists()"
Severity: #error

Profile: EregisterCduFulfilmentTask
Parent: Task
Id: eregister-cdu-fulfilment-task
Title: "eRegister CDU Fulfilment Task"
Description: """
The task that asks the CDU (Central Dispensing Unit) to fulfil one published MedicationRequest. Requested by the
originating facility, owned by the CDU Organization (`labonfhir.bonolo.cduOrganization`, default `1-LESOTHO-CDU`). The
Bonolo server accepts no other kind of Task (HAPI-0575), which is why the lab push's Task is never sent there.
"""
* insert ImplementedProfile
* meta.profile 1..* MS
* meta.profile ^comment = "Contains http://fhir.health.gov.ls/bonolo-cdu/StructureDefinition/cdu-fulfilment-task."
* obeys eregister-cdu-task-profile
* identifier 1..* MS
* identifier ^slicing.discriminator.type = #value
* identifier ^slicing.discriminator.path = "system"
* identifier ^slicing.rules = #open
* identifier contains taskId 1..1 MS
* identifier[taskId].system = $sid-cdu-task (exactly)
* identifier[taskId].value 1..1
* identifier[taskId] ^short = "The OpenMRS drug order UUID (one task per order)"
* status = #requested (exactly)
* intent = #order (exactly)
* code 1..1 MS
* code = $task-code#fulfill
* focus 1..1 MS
* focus only Reference(MedicationRequest)
* focus ^comment = "urn:uuid of the MedicationRequest entry in the same bundle."
* for 1..1 MS
* for only Reference(Patient)
* authoredOn 1..1 MS
* lastModified 1..1 MS
* requester 1..1 MS
* requester only Reference(Organization)
* requester ^short = "The originating facility (Organization on the Bonolo server)"
* owner 1..1 MS
* owner only Reference(Organization)
* owner ^short = "The CDU (Organization on the Bonolo server)"

Invariant: eregister-cdu-task-profile
Description: "The Task declares the Bonolo cdu-fulfilment-task profile."
Expression: "meta.profile.where($this = 'http://fhir.health.gov.ls/bonolo-cdu/StructureDefinition/cdu-fulfilment-task').exists()"
Severity: #error

Profile: EregisterCduPublicationBundle
Parent: Bundle
Id: eregister-cdu-publication-bundle
Title: "eRegister CDU Publication Bundle (INT-01)"
Description: """
What eRegister POSTs to the Bonolo FHIR server (`labonfhir.lisUrl`) for **one ART drug order**: the Patient, the
MedicationRequest and the CDU fulfilment Task. Every entry is a conditional create (`POST` with `ifNoneExist` on its
business identifier) with a `urn:uuid` fullUrl; the server assigns the ids, and a re-send after a partial failure is
harmless. Facility, CDU and pickup point are not in the bundle: they are master data on the Bonolo server, referenced
as `Organization/<id>` and `Location/<id>`.
"""
* insert ImplementedProfile
* type = #transaction (exactly)
* entry 3..3 MS
* entry.fullUrl 1..1 MS
* entry.fullUrl ^short = "urn:uuid:<patient uuid | order uuid | name-based UUID of Task/<order uuid>>"
* entry.resource 1..1 MS
* entry.resource only EregisterCduPatient or EregisterCduMedicationRequest or EregisterCduFulfilmentTask
* entry.request 1..1 MS
* entry.request.method = #POST (exactly)
* entry.request.url 1..1 MS
* entry.request.url ^short = "Patient | MedicationRequest | Task"
* entry.request.ifNoneExist 1..1 MS
* entry.request.ifNoneExist ^short = "identifier=<system>|<value>: eregister-id, eregister-order-uuid or cdu-fulfilment-task"
* obeys cdu-bundle-1 and cdu-bundle-2

Invariant: cdu-bundle-1
Description: "The bundle holds one Patient, one MedicationRequest and one Task."
Expression: "entry.resource.ofType(Patient).count() = 1 and entry.resource.ofType(MedicationRequest).count() = 1 and entry.resource.ofType(Task).count() = 1"
Severity: #error

Invariant: cdu-bundle-2
Description: "Every fullUrl is a urn:uuid."
Expression: "entry.all(fullUrl.startsWith('urn:uuid:'))"
Severity: #error

Profile: BonoloMedicationDispense
Parent: MedicationDispense
Id: bonolo-medication-dispense
Title: "Bonolo MedicationDispense (read by eRegister)"
Description: """
Written to the Bonolo server by the **dispensing side** (CDU, e-locker, retail pharmacy or outreach) when medication is
handed over. The eRegister scheduler task *Bonolo Fetch Medication Dispenses* (every 300 s) reads the MedicationDispense
resources changed since its last run and maps them back onto the drug order:

| `status` | Effect in OpenMRS |
|---|---|
| `completed` | Bahmni's *Dispensed* obs (concept `ff0d6d6a-e276-11e4-900f-080027b662ec`, true) is saved, linked to the drug order; the prescription is then re-sent |
| `in-progress` | Logged only: this OpenMRS (before 2.2) has no fulfiller status to store a partial dispense |
| `declined`, `entered-in-error` | Logged only |

The drug order is looked up by the **id** in `authorizingPrescription` (`MedicationRequest/<id>`), taken as the OpenMRS
order UUID. INT-01 lets the server assign MedicationRequest ids, so this lookup only works if the dispensing side refers
to the order UUID: see [Findings](findings.html) P1.
"""
* insert ImplementedProfile
* status MS
* status ^short = "completed | in-progress | declined | entered-in-error are acted on"
* medication[x] MS
* subject 1..1 MS
* subject only Reference(Patient)
* authorizingPrescription 1..1 MS
* authorizingPrescription only Reference(MedicationRequest)
* authorizingPrescription ^short = "MedicationRequest/<id>: eRegister reads the id as the OpenMRS order UUID"
* quantity MS
* whenHandedOver MS
* whenHandedOver ^comment = "Becomes the obsDatetime of the Dispensed obs (now, if absent)."
* location MS
* location ^short = "The pickup site where it was handed over"
