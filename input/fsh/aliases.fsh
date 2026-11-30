Alias: $loinc = http://loinc.org
Alias: $sct = http://snomed.info/sct
Alias: $v2-0203 = http://terminology.hl7.org/CodeSystem/v2-0203
Alias: $task-identifier = http://fhir.openmrs.org/ext/task/identifier
Alias: $encounter-tag = http://fhir.openmrs.org/ext/encounter-tag
Alias: $disa = http://health.gov.ls/laboratory-services/
// Lab on FHIR's send-time re-coding writes the DISA system WITHOUT the trailing slash (see Findings L1)
Alias: $disa-noslash = http://health.gov.ls/laboratory-services
Alias: $openlis-id = http://openelis-global.org/pat_nationalId
Alias: $diag-service = http://terminology.hl7.org/CodeSystem/v2-0074
Alias: $obs-category = http://terminology.hl7.org/CodeSystem/observation-category
Alias: $ciel = https://openconceptlab.org/orgs/CIEL/sources/CIEL
Alias: $encounter-type = http://fhir.openmrs.org/code-system/encounter-type
Alias: $location-tag = http://fhir.openmrs.org/ext/location-tag
Alias: $provider-identifier = http://fhir.openmrs.org/ext/provider/identifier
// --- Bonolo Health pushes (prescriptions INT-01, HIV follow-up), implemented in the eRegister Lab on FHIR build
Alias: $eregister-concept = http://health.gov.ls/fhir/CodeSystem/eregister-concept
Alias: $openmrs-medicine = http://fhir.openmrs.org/ext/medicine
Alias: $contact-point-system = http://hl7.org/fhir/contact-point-system
Alias: $task-code = http://hl7.org/fhir/CodeSystem/task-code
// The Bonolo Health CDU FHIR IG (owned by the Bonolo / CDU side; not a dependency of this guide)
Alias: $bonolo-patient = http://fhir.health.gov.ls/bonolo-cdu/StructureDefinition/bonolo-patient
Alias: $bonolo-medication-request = http://fhir.health.gov.ls/bonolo-cdu/StructureDefinition/bonolo-medication-request
Alias: $cdu-fulfilment-task = http://fhir.health.gov.ls/bonolo-cdu/StructureDefinition/cdu-fulfilment-task
Alias: $ext-pickup-point = http://fhir.health.gov.ls/bonolo-cdu/StructureDefinition/pickup-point
Alias: $ext-requested-pickup-date = http://fhir.health.gov.ls/bonolo-cdu/StructureDefinition/requested-pickup-date
Alias: $ext-originating-facility = http://fhir.health.gov.ls/bonolo-cdu/StructureDefinition/originating-facility
Alias: $art-regimen = http://fhir.health.gov.ls/bonolo-cdu/CodeSystem/art-regimen
Alias: $cdu-programme = http://fhir.health.gov.ls/bonolo-cdu/CodeSystem/cdu-programme
// Identifier systems under http://fhir.health.gov.ls/sid/ (labonfhir.identifierSystemBase)
Alias: $sid-eregister-id = http://fhir.health.gov.ls/sid/eregister-id
Alias: $sid-national-id = http://fhir.health.gov.ls/sid/national-id
Alias: $sid-hiv-program-id = http://fhir.health.gov.ls/sid/hiv-program-id
Alias: $sid-new-hiv-program-id = http://fhir.health.gov.ls/sid/eregister-new-hiv-program-id
Alias: $sid-order-uuid = http://fhir.health.gov.ls/sid/eregister-order-uuid
Alias: $sid-cdu-task = http://fhir.health.gov.ls/sid/cdu-fulfilment-task
Alias: $sid-org-unit = http://fhir.health.gov.ls/sid/dhis2-org-unit
Alias: $sid-pickup-point = http://fhir.health.gov.ls/sid/pickup-point-code
Alias: $sid-obs-uuid = http://fhir.health.gov.ls/sid/eregister-obs-uuid
Alias: $sid-encounter-uuid = http://fhir.health.gov.ls/sid/eregister-encounter-uuid
Alias: $sid-visit-uuid = http://fhir.health.gov.ls/sid/eregister-visit-uuid
Alias: $sid-provider-uuid = http://fhir.health.gov.ls/sid/eregister-provider-uuid
Alias: $sid-location-uuid = http://fhir.health.gov.ls/sid/eregister-location-uuid
Alias: $sid-facility-code = http://fhir.health.gov.ls/sid/eregister-facility-code
