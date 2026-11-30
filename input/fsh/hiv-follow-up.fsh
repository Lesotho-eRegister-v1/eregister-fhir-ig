// ---------------------------------------------------------------------------
// HIV follow-up push: one transaction per encounter of the "HIV Treatment and
// Care Follow Up 2026" form, sent to the Bonolo FHIR server (labonfhir.lisUrl)
// by the eRegister Lab on FHIR build (api/hivfollowup).
// ---------------------------------------------------------------------------

Profile: HivFollowUpBonoloObservation
Parent: Observation
Id: hiv-follow-up-bonolo-observation
Title: "HIV Follow-up Bonolo Health Observation"
Description: """
One answer of the *Bonolo Health* section of the *HIV Treatment and Care Follow Up 2026* form, or the section itself.
The section (obs group, concept `887d6e74-…`) becomes a parent Observation with no value whose `hasMember` points to one
Observation per configured question that has an answer (`labonfhir.hivFollowUp.bonoloFields`). The id is the OpenMRS obs
UUID. When Bahmni voids an obs on edit, the same id is re-sent with status `entered-in-error` and left out of the
parent's `hasMember`. Questions of the form outside the section (`labonfhir.hivFollowUp.formFields`, default *Return
visit date*) are sent as standalone Observations without a parent, and only when the encounter has a Bonolo Health
section to send.
"""
* insert ImplementedProfile
* obeys hiv-obs-status and hiv-obs-group-value and hiv-obs-concept-system
* identifier 1..* MS
* identifier ^slicing.discriminator.type = #value
* identifier ^slicing.discriminator.path = "system"
* identifier ^slicing.rules = #open
* identifier contains obsUuid 1..1 MS
* identifier[obsUuid].system = $sid-obs-uuid (exactly)
* identifier[obsUuid].value 1..1
* status MS
* status ^short = "final | entered-in-error (voided obs)"
* category 1..* MS
* category ^comment = "labonfhir.hivFollowUp.observationCategory, default http://terminology.hl7.org/CodeSystem/observation-category|social-history."
* code MS
* code ^comment = "The concept as FHIR2's ConceptTranslator gives it: the concept UUID coding (system http://health.gov.ls/fhir/CodeSystem/eregister-concept) plus one coding per concept mapping whose source has a URL in fhir_concept_source."
* subject 1..1 MS
* subject only Reference(Patient)
* encounter 1..1 MS
* encounter only Reference(Encounter)
* effective[x] only dateTime
* effective[x] MS
* effective[x] ^comment = "The obs date and time."
* performer MS
* performer only Reference(Practitioner)
* performer ^comment = "The encounter's providers."
* value[x] MS
* value[x] ^comment = "By the concept's datatype: coded → CodeableConcept, text → string, date → dateTime with day precision, datetime → dateTime, numeric → Quantity (with the concept's units), Boolean → boolean."
* hasMember MS
* hasMember only Reference(HivFollowUpBonoloObservation)
* hasMember ^comment = "On the parent (the Bonolo Health group) only."

Invariant: hiv-obs-status
Description: "Status is final, or entered-in-error for a voided obs."
Expression: "status = 'final' or status = 'entered-in-error'"
Severity: #error

Invariant: hiv-obs-group-value
Description: "The parent (with hasMember) has no value; a member has a value."
Expression: "hasMember.exists() xor value.exists()"
Severity: #error

Invariant: hiv-obs-concept-system
Description: "The code includes the concept UUID coding with the eRegister concept system."
Expression: "code.coding.where(system = 'http://health.gov.ls/fhir/CodeSystem/eregister-concept').exists()"
Severity: #error

Profile: HivFollowUpBundle
Parent: Bundle
Id: hiv-follow-up-bundle
Title: "HIV Follow-up Transaction Bundle"
Description: """
What eRegister POSTs to the Bonolo FHIR server (`labonfhir.lisUrl`) for one encounter of the *HIV Treatment and Care
Follow Up 2026* form, about 15 seconds after the last save event of that encounter. It holds the Bonolo Health
Observations and the resources they refer to: the Patient, the form encounter and its visit (both Encounter, as FHIR2
models them), Practitioners and Locations. With `labonfhir.hivFollowUp.includeOrders = true` it also carries the
encounter's lab ServiceRequests and drug MedicationRequests with their Medications (off by default).

Every entry has `fullUrl` = `urn:uuid:<OpenMRS uuid>` and references inside the bundle use those urn:uuids. The Patient
is a conditional create (`POST Patient`, `ifNoneExist` on the eRegister ID) so the patient INT-01 created is reused;
every other entry is `PUT <Type>/<OpenMRS uuid>`, so a re-send updates the same resources.
"""
* insert ImplementedProfile
* type = #transaction (exactly)
* entry 3..* MS
* entry.fullUrl 1..1 MS
* entry.resource 1..1 MS
* entry.request 1..1 MS
* entry.request.method MS
* entry.request.url 1..1 MS
* entry.request.ifNoneExist MS
* obeys hiv-bundle-1 and hiv-bundle-2 and hiv-bundle-3 and hiv-bundle-4

Invariant: hiv-bundle-1
Description: "Exactly one Patient, at least one Encounter."
Expression: "entry.resource.ofType(Patient).count() = 1 and entry.resource.ofType(Encounter).exists()"
Severity: #error

Invariant: hiv-bundle-2
Description: "Every fullUrl is a urn:uuid."
Expression: "entry.all(fullUrl.startsWith('urn:uuid:'))"
Severity: #error

Invariant: hiv-bundle-3
Description: "The Patient is a conditional create on its eRegister ID."
Expression: "entry.where(resource is Patient).all(request.method = 'POST' and request.url = 'Patient' and request.ifNoneExist.startsWith('identifier=http://fhir.health.gov.ls/sid/eregister-id|'))"
Severity: #error

Invariant: hiv-bundle-4
Description: "Every entry other than the Patient is a PUT by id."
Expression: "entry.where((resource is Patient).not()).all(request.method = 'PUT')"
Severity: #error

// --- Example (synthetic people, ids and dates; real concept UUIDs) -----------

Instance: example-hiv-patient
InstanceOf: EregisterCduPatient
Usage: #inline
* meta.profile[+] = $bonolo-patient
* identifier[eregisterId].system = $sid-eregister-id
* identifier[eregisterId].value = "B10110000001"
* identifier[eregisterId].use = #official
* name[0].family = "EXAMPLE"
* name[0].given[0] = "LINEO"
* gender = #female
* birthDate = "1988-07-03"

Instance: example-hiv-practitioner
InstanceOf: Practitioner
Usage: #inline
* id = "6f0be6a2-6c1d-4f7b-9a3e-1b2c3d4e5f01"
* identifier[0].system = $sid-provider-uuid
* identifier[0].value = "6f0be6a2-6c1d-4f7b-9a3e-1b2c3d4e5f01"
* name[0].family = "Clinician"
* name[0].given[0] = "Example"

Instance: example-hiv-location
InstanceOf: Location
Usage: #inline
* id = "7a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c01"
* identifier[0].system = $sid-location-uuid
* identifier[0].value = "7a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c01"
* identifier[1].system = $sid-facility-code
* identifier[1].value = "X000"
* name = "Example Health Centre"
* status = #active

Instance: example-hiv-visit
InstanceOf: Encounter
Usage: #inline
* id = "1c2d3e4f-5a6b-4c7d-8e9f-0a1b2c3d4e01"
* meta.tag[0] = $encounter-tag#visit "Visit"
* identifier[0].system = $sid-visit-uuid
* identifier[0].value = "1c2d3e4f-5a6b-4c7d-8e9f-0a1b2c3d4e01"
* status = #unknown
* class = http://terminology.hl7.org/CodeSystem/v3-ActCode#AMB "ambulatory"
* subject.reference = "urn:uuid:5b0f8a4e-7d0c-4f43-9a1e-2c3d4e5f6a01"
* period.start = "2026-11-21T08:30:00+02:00"
* location[0].location.reference = "urn:uuid:7a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c01"

Instance: example-hiv-encounter
InstanceOf: Encounter
Usage: #inline
* id = "2d3e4f5a-6b7c-4d8e-9f0a-1b2c3d4e5f01"
* meta.tag[0] = $encounter-tag#encounter "Encounter"
* identifier[0].system = $sid-encounter-uuid
* identifier[0].value = "2d3e4f5a-6b7c-4d8e-9f0a-1b2c3d4e5f01"
* status = #unknown
* class = http://terminology.hl7.org/CodeSystem/v3-ActCode#AMB "ambulatory"
* type[0].coding[0].system = "http://fhir.openmrs.org/code-system/encounter-type"
* type[0].coding[0].code = #81852aee-3f10-11e4-adec-0800271c1b75
* type[0].coding[0].display = "Consultation"
* subject.reference = "urn:uuid:5b0f8a4e-7d0c-4f43-9a1e-2c3d4e5f6a01"
* participant[0].individual.reference = "urn:uuid:6f0be6a2-6c1d-4f7b-9a3e-1b2c3d4e5f01"
* period.start = "2026-11-21T09:10:00+02:00"
* location[0].location.reference = "urn:uuid:7a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c01"
* partOf.reference = "urn:uuid:1c2d3e4f-5a6b-4c7d-8e9f-0a1b2c3d4e01"

RuleSet: HivObsBase(id)
* id = "{id}"
* identifier[obsUuid].system = $sid-obs-uuid
* identifier[obsUuid].value = "{id}"
* status = #final
* category[0] = http://terminology.hl7.org/CodeSystem/observation-category#social-history
* subject.reference = "urn:uuid:5b0f8a4e-7d0c-4f43-9a1e-2c3d4e5f6a01"
* encounter.reference = "urn:uuid:2d3e4f5a-6b7c-4d8e-9f0a-1b2c3d4e5f01"
* effectiveDateTime = "2026-11-21T09:10:00+02:00"
* performer[0].reference = "urn:uuid:6f0be6a2-6c1d-4f7b-9a3e-1b2c3d4e5f01"

Instance: example-hiv-bonolo-group
InstanceOf: HivFollowUpBonoloObservation
Usage: #inline
* insert HivObsBase(3e4f5a6b-7c8d-4e9f-8a0b-1c2d3e4f5a01)
* code = $eregister-concept#887d6e74-5bda-4dbc-b011-8debcf16abcf "Bonolo Health"
* code.text = "Bonolo Health"
* hasMember[0].reference = "urn:uuid:3e4f5a6b-7c8d-4e9f-8a0b-1c2d3e4f5a02"
* hasMember[1].reference = "urn:uuid:3e4f5a6b-7c8d-4e9f-8a0b-1c2d3e4f5a03"
* hasMember[2].reference = "urn:uuid:3e4f5a6b-7c8d-4e9f-8a0b-1c2d3e4f5a04"
* hasMember[3].reference = "urn:uuid:3e4f5a6b-7c8d-4e9f-8a0b-1c2d3e4f5a05"
* hasMember[4].reference = "urn:uuid:3e4f5a6b-7c8d-4e9f-8a0b-1c2d3e4f5a06"
* hasMember[5].reference = "urn:uuid:3e4f5a6b-7c8d-4e9f-8a0b-1c2d3e4f5a07"

Instance: example-hiv-type-of-visit
InstanceOf: HivFollowUpBonoloObservation
Usage: #inline
* insert HivObsBase(3e4f5a6b-7c8d-4e9f-8a0b-1c2d3e4f5a02)
* code = $eregister-concept#b852cc59-30d0-4ac4-b793-778cb36f2922 "Type of Visit"
* code.text = "Type of Visit"
* valueCodeableConcept = $eregister-concept#a22bfb7f-ef8d-44cc-b98e-11aed3305c1c "Revisit"
* valueCodeableConcept.text = "Revisit"

Instance: example-hiv-locker-type
InstanceOf: HivFollowUpBonoloObservation
Usage: #inline
* insert HivObsBase(3e4f5a6b-7c8d-4e9f-8a0b-1c2d3e4f5a03)
* code = $eregister-concept#c128a7a7-45e9-4313-a49a-75b67b060456 "Pick-up Locker Type"
* code.text = "Pick-up Locker Type"
* valueCodeableConcept = $eregister-concept#59b6f57b-770c-4168-9a79-f910dd6cb19f "E-locker"
* valueCodeableConcept.text = "E-locker"

Instance: example-hiv-district
InstanceOf: HivFollowUpBonoloObservation
Usage: #inline
* insert HivObsBase(3e4f5a6b-7c8d-4e9f-8a0b-1c2d3e4f5a04)
* code = $eregister-concept#79186178-1fed-4645-9d12-bfac0956ac56 "Pick-up District"
* code.text = "Pick-up District"
* valueCodeableConcept = $eregister-concept#bd84b856-7699-49d9-a8cf-baad451d54d1 "Pick-up District Maseru"
* valueCodeableConcept.text = "Pick-up District Maseru"

Instance: example-hiv-e-locker-maseru
InstanceOf: HivFollowUpBonoloObservation
Usage: #inline
* insert HivObsBase(3e4f5a6b-7c8d-4e9f-8a0b-1c2d3e4f5a05)
* code = $eregister-concept#cfee8964-e9b0-4a09-8ad7-fb48bd643a46 "E-locker Pickup Location Maseru"
* code.text = "E-locker Pickup Location Maseru"
* valueCodeableConcept = $eregister-concept#e7bf3d40-3b35-464c-bac4-1f0d33401fb7 "Maseru Mall"
* valueCodeableConcept.text = "Maseru Mall"

Instance: example-hiv-drug-allergies
InstanceOf: HivFollowUpBonoloObservation
Usage: #inline
* insert HivObsBase(3e4f5a6b-7c8d-4e9f-8a0b-1c2d3e4f5a06)
* code = $eregister-concept#0ddc8607-586a-4beb-bd78-c22f45a08054 "MDR-TB, Any known drug allergies"
* code.text = "MDR-TB, Any known drug allergies"
* valueCodeableConcept = $eregister-concept#a2065636-5326-40f5-aed6-0cc2cca81ccc "Yes"
* valueCodeableConcept.text = "Yes"

Instance: example-hiv-drug-allergy-details
InstanceOf: HivFollowUpBonoloObservation
Usage: #inline
* insert HivObsBase(3e4f5a6b-7c8d-4e9f-8a0b-1c2d3e4f5a07)
* code = $eregister-concept#9e29ee3b-c125-457e-b333-0461db54079a "If yes, please specify"
* code.text = "If yes, please specify"
* valueString = "Cotrimoxazole"

Instance: example-hiv-return-visit-date
InstanceOf: HivFollowUpBonoloObservation
Usage: #inline
* insert HivObsBase(3e4f5a6b-7c8d-4e9f-8a0b-1c2d3e4f5a08)
* code = $eregister-concept#88489023-783b-4021-b7a9-05ca9877bf67 "Return visit date"
* code.text = "Return visit date"
* valueDateTime = "2027-02-19"

RuleSet: HivPut(index, type, uuid, instance)
* entry[{index}].fullUrl = "urn:uuid:{uuid}"
* entry[{index}].resource = {instance}
* entry[{index}].request.method = #PUT
* entry[{index}].request.url = "{type}/{uuid}"

Instance: example-hiv-follow-up-bundle
InstanceOf: HivFollowUpBundle
Title: "HIV follow-up bundle of one encounter"
Description: "The Bonolo Health section of one HIV Treatment and Care Follow Up 2026 encounter (Type of Visit, pickup type, district and site, drug allergies and their details) and the Return visit date, with the resources it refers to. Orders are not included (labonfhir.hivFollowUp.includeOrders = false)."
* type = #transaction
* entry[0].fullUrl = "urn:uuid:5b0f8a4e-7d0c-4f43-9a1e-2c3d4e5f6a01"
* entry[0].resource = example-hiv-patient
* entry[0].request.method = #POST
* entry[0].request.url = "Patient"
* entry[0].request.ifNoneExist = "identifier=http://fhir.health.gov.ls/sid/eregister-id|B10110000001"
* insert HivPut(1, Practitioner, 6f0be6a2-6c1d-4f7b-9a3e-1b2c3d4e5f01, example-hiv-practitioner)
* insert HivPut(2, Location, 7a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c01, example-hiv-location)
* insert HivPut(3, Encounter, 1c2d3e4f-5a6b-4c7d-8e9f-0a1b2c3d4e01, example-hiv-visit)
* insert HivPut(4, Encounter, 2d3e4f5a-6b7c-4d8e-9f0a-1b2c3d4e5f01, example-hiv-encounter)
* insert HivPut(5, Observation, 3e4f5a6b-7c8d-4e9f-8a0b-1c2d3e4f5a01, example-hiv-bonolo-group)
* insert HivPut(6, Observation, 3e4f5a6b-7c8d-4e9f-8a0b-1c2d3e4f5a02, example-hiv-type-of-visit)
* insert HivPut(7, Observation, 3e4f5a6b-7c8d-4e9f-8a0b-1c2d3e4f5a03, example-hiv-locker-type)
* insert HivPut(8, Observation, 3e4f5a6b-7c8d-4e9f-8a0b-1c2d3e4f5a04, example-hiv-district)
* insert HivPut(9, Observation, 3e4f5a6b-7c8d-4e9f-8a0b-1c2d3e4f5a05, example-hiv-e-locker-maseru)
* insert HivPut(10, Observation, 3e4f5a6b-7c8d-4e9f-8a0b-1c2d3e4f5a06, example-hiv-drug-allergies)
* insert HivPut(11, Observation, 3e4f5a6b-7c8d-4e9f-8a0b-1c2d3e4f5a07, example-hiv-drug-allergy-details)
* insert HivPut(12, Observation, 3e4f5a6b-7c8d-4e9f-8a0b-1c2d3e4f5a08, example-hiv-return-visit-date)
