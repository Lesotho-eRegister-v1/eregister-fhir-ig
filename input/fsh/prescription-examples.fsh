// ---------------------------------------------------------------------------
// Examples for the Bonolo prescription push (INT-01) and dispensing read-back.
// Concept, identifier-type and pickup-site UUIDs and the Bonolo codes are real.
// People, identifier values, order UUIDs, server ids and dates are SYNTHETIC.
// ---------------------------------------------------------------------------

Instance: example-cdu-patient
InstanceOf: EregisterCduPatient
Usage: #inline
Title: "CDU patient"
Description: "Synthetic patient after the push has filtered identifiers, typed the Primary and Secondary Contacts and removed person-attribute extensions."
* meta.profile[+] = $bonolo-patient
* identifier[eregisterId].system = $sid-eregister-id
* identifier[eregisterId].value = "B10110000001"
* identifier[eregisterId].use = #official
* identifier[nationalId].system = $sid-national-id
* identifier[nationalId].value = "000000000001"
* identifier[hivProgramId].system = $sid-hiv-program-id
* identifier[hivProgramId].value = "0000001/01-26"
* active = true
* name[0].family = "EXAMPLE"
* name[0].given[0] = "LINEO"
* telecom[0].system = #phone
* telecom[0].use = #mobile
* telecom[0].value = "50000000"
* telecom[1].system = #phone
* telecom[1].use = #mobile
* telecom[1].value = "60000000"
* telecom[1].rank = 2
* gender = #female
* birthDate = "1988-07-03"

Instance: example-cdu-medication-request
InstanceOf: EregisterCduMedicationRequest
Usage: #inline
Title: "ART drug order: 1j, 90 days, Maseru Mall"
Description: "One drug order of regimen 1j=TDF-3TC-DTG, to be collected at Maseru Mall (Collect & Go code 501)."
* meta.profile[+] = $bonolo-medication-request
* extension[0].url = $ext-pickup-point
* extension[0].valueReference.reference = "Location/501"
* extension[1].url = $ext-requested-pickup-date
* extension[1].valueDate = "2027-02-19"
* extension[2].url = $ext-originating-facility
* extension[2].valueReference.reference = "Organization/example-facility"
* identifier[orderUuid].system = $sid-order-uuid
* identifier[orderUuid].value = "0f6f2b6e-6c2a-4a55-9a0e-6f3b8d1c2a01"
* status = #active
* intent = #order
* category[0].coding[0] = $cdu-programme#ART "Antiretroviral therapy"
* medicationCodeableConcept.coding[0] = $art-regimen#1j "TDF/3TC/DTG"
* subject.reference = "urn:uuid:5b0f8a4e-7d0c-4f43-9a1e-2c3d4e5f6a01"
* authoredOn = "2026-11-21T09:15:00+02:00"
* requester.display = "Example Prescriber"
* dosageInstruction[0].patientInstruction = "1 Tablet(s), Oral, Once a day, for 90 Day(s). As directed"
* dispenseRequest.expectedSupplyDuration = 90 'd' "days"

Instance: example-cdu-fulfilment-task
InstanceOf: EregisterCduFulfilmentTask
Usage: #inline
Title: "CDU fulfilment task"
Description: "Asks the CDU to fulfil the MedicationRequest above."
* meta.profile[+] = $cdu-fulfilment-task
* identifier[taskId].system = $sid-cdu-task
* identifier[taskId].value = "0f6f2b6e-6c2a-4a55-9a0e-6f3b8d1c2a01"
* status = #requested
* intent = #order
* code = $task-code#fulfill
* focus.reference = "urn:uuid:0f6f2b6e-6c2a-4a55-9a0e-6f3b8d1c2a01"
* for.reference = "urn:uuid:5b0f8a4e-7d0c-4f43-9a1e-2c3d4e5f6a01"
* authoredOn = "2026-11-21T09:15:00+02:00"
* lastModified = "2026-11-21T09:15:00+02:00"
* requester.reference = "Organization/example-facility"
* owner.reference = "Organization/example-cdu"

Instance: example-cdu-publication-bundle
InstanceOf: EregisterCduPublicationBundle
Title: "INT-01 publication of one ART drug order"
Description: "The transaction eRegister POSTs to the Bonolo server for one ART drug order. Organization and Location ids are the Bonolo server's own (synthetic here)."
* type = #transaction
* entry[0].fullUrl = "urn:uuid:5b0f8a4e-7d0c-4f43-9a1e-2c3d4e5f6a01"
* entry[0].resource = example-cdu-patient
* entry[0].request.method = #POST
* entry[0].request.url = "Patient"
* entry[0].request.ifNoneExist = "identifier=http://fhir.health.gov.ls/sid/eregister-id|B10110000001"
* entry[1].fullUrl = "urn:uuid:0f6f2b6e-6c2a-4a55-9a0e-6f3b8d1c2a01"
* entry[1].resource = example-cdu-medication-request
* entry[1].request.method = #POST
* entry[1].request.url = "MedicationRequest"
* entry[1].request.ifNoneExist = "identifier=http://fhir.health.gov.ls/sid/eregister-order-uuid|0f6f2b6e-6c2a-4a55-9a0e-6f3b8d1c2a01"
* entry[2].fullUrl = "urn:uuid:8c1d2e3f-4a5b-3c6d-8e7f-9a0b1c2d3e01"
* entry[2].resource = example-cdu-fulfilment-task
* entry[2].request.method = #POST
* entry[2].request.url = "Task"
* entry[2].request.ifNoneExist = "identifier=http://fhir.health.gov.ls/sid/cdu-fulfilment-task|0f6f2b6e-6c2a-4a55-9a0e-6f3b8d1c2a01"

Instance: example-bonolo-dispense
InstanceOf: BonoloMedicationDispense
Title: "Dispensed at the e-locker"
Description: "Written by the dispensing side. eRegister saves a Dispensed obs on the drug order whose UUID is the id in authorizingPrescription."
* status = #completed
* medicationCodeableConcept = $art-regimen#1j "TDF/3TC/DTG"
* subject.reference = "Patient/example-bonolo-server-patient"
* authorizingPrescription.reference = "MedicationRequest/0f6f2b6e-6c2a-4a55-9a0e-6f3b8d1c2a01"
* quantity.value = 90
* quantity.unit = "tablet"
* whenHandedOver = "2026-11-28T14:02:00+02:00"
* location.reference = "Location/501"
