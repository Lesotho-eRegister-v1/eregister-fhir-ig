<figure>
<img src="architecture.svg" alt="FHIR2 layers: servlet, resource providers, services, translators and DAOs over the OpenMRS database, with Lab on FHIR calling the services in-process" style="max-width:100%"/>
<figcaption>FHIR2 layers and where Lab on FHIR plugs in.</figcaption>
</figure>


### How the three modules fit together

```
                  ┌─ OpenMRS / Bahmni (Tomcat) ────────────────────────────────────────────────────────────────┐
                  │                                                                                            │
                  │                                                                                            │
FHIR clients   ───┼────> /openmrs/ws/fhir2/R4 -> FhirRestServlet   (HAPI RestfulServer)                        │
(Bahmni apps,  ───┼────> /openmrs/ws/fhir2/R3 -> FhirR3RestServlet (STU3 <-> R4 conversion)                    │
 curl, OpenHIM,   │           │                                                                                │
 LIS, ...)        │           v                                                                                │
                  │      @R4Provider ResourceProviders  <-- Bahmni FHIR2 Addl Extension adds/overrides         │
                  │           │                                                                                │
                  │           v                                                                                │
                  │      Fhir*Service (interfaces)      <-- LabOnFHIR calls these in-process                   │
                  │           │                          (FhirTaskService, FhirObservationService,             │
                  │           v                           FhirDiagnosticReportService, ...)                    │
                  │      Translators   +   DAOs (Hibernate Criteria / SearchQuery)                             │
                  │           │                                                                                │
                  │           v                                                                                │
                  │      OpenMRS DB (patient, encounter, obs, orders, test_order, fhir_task, ...)              │
                  │                                                                                            │
                  │      LabOnFHIR: event listeners -> LabOrderHandler -> FHIR2 TaskService                    │
                  │                 scheduler tasks (FetchTaskUpdates / RetryFailedTasks)                      │
                  │                 HAPI IGenericClient ────────────┐                                          │
                  │                                                 │                                          │
                  │                                                 │                                          │
                  └─────────────────────────────────────────────────┼──────────────────────────────────────────┘
                                                                    │
                                                                    │ FHIR R4 (JSON)
                                                                    v
                                              ┌────────────────────────────────────────────┐
                                              │ LIS HAPI FHIR server (labonfhir.lisUrl)    │
                                              │ e.g. OpenELIS / DISA hapi-fhir-jpaserver   │
                                              └────────────────────────────────────────────┘
```

### FHIR2 module (1.9.0)

#### Packaging
```
fhir2-1.9.0-SNAPSHOT.omod
├── config.xml, liquibase.xml, moduleApplicationContext.xml, webModuleApplicationContext.xml
├── org/openmrs/module/fhir2/          (omod/web layer)
│   ├── web/servlet/FhirRestServlet          → R4 HAPI RestfulServer
│   ├── web/servlet/FhirR3RestServlet        → STU3 HAPI RestfulServer
│   ├── web/filter/ForwardingFilter          → maps /ws/fhir2/R4/* and /ws/fhir2/R3/* onto the servlets (/ms/fhir2Servlet…)
│   ├── web/filter/AuthenticationFilter      → HTTP Basic / OpenMRS session auth
│   ├── web/authentication/RequireAuthenticationInterceptor
│   ├── web/util/SummaryInterceptor, DisableCacheInterceptor, OpenmrsFhirAddressStrategy
│   └── narrative/OpenmrsThymeleafNarrativeGenerator (+ templates)
└── lib/
    ├── fhir2-api-1.9.0-SNAPSHOT.jar         → providers, services, translators, DAOs, search
    ├── fhir2-api-2.1 / 2.2 / 2.5 / 2.6      → version-conditional beans (@OpenmrsProfile)
    └── hapi-fhir-* 5.4.0, org.hl7.fhir.* 5.4.0, thymeleaf, jackson, guava, caffeine …
```

#### Layering (from the module README, confirmed against the jar's package layout)

| Layer | Package | Responsibility |
|---|---|---|
| **ResourceProvider** | `org.openmrs.module.fhir2.providers.r4` / `.r3` | HAPI `IResourceProvider`s annotated `@R4Provider` / `@R3Provider`. They parse HTTP and search params and delegate to Services. R3 providers convert R4↔STU3. |
| **Service** | `org.openmrs.module.fhir2.api` (+ `.impl`) | `FhirPatientService`, `FhirObservationService`, `FhirTaskService`… Business logic, coordinating Translator + DAO. Also usable from other modules. |
| **Translator** | `org.openmrs.module.fhir2.api.translators` (+ `.impl`) | OpenMRS object ⇄ FHIR resource mapping (`OpenmrsFhirUpdatableTranslator`). |
| **DAO** | `org.openmrs.module.fhir2.api.dao` (+ `.impl`) | Hibernate Criteria queries that implement FHIR search directly in SQL. This is the only layer that touches OpenMRS core services. |
| **Search** | `org.openmrs.module.fhir2.api.search` | `SearchParameterMap`, `SearchQuery`, `SearchQueryInclude` (for `_include`/`_revinclude`), paging bundle providers. |

#### Version-conditional jars
| Jar | Loaded when core ≥ | Adds |
|---|---|---|
| `fhir2-api-2.1` | 2.1 | Group via Cohort membership (`FhirCohortMembershipDao`, `GroupMemberTranslator`), Observation status/interpretation |
| `fhir2-api-2.2` | 2.2 | Condition backed by core `conditions` table (+ clinical/verification status), MedicationRequest status, 2.2-specific Encounter DAO, `_include` support (`SearchQueryInclude_2_2`) |
| `fhir2-api-2.5` | 2.5 | `Location.type` via location attribute |
| `fhir2-api-2.6` | 2.6 | **MedicationDispense** backed by core `medication_dispense` |

#### OpenMRS → FHIR resource mapping
| FHIR resource | OpenMRS source |
|---|---|
| Patient | `patient` + `person` + identifiers/names/addresses |
| Person | `person` |
| RelatedPerson | `relationship` |
| Practitioner | `provider` (and `users`) |
| Encounter | **both** `encounter` and `visit` (distinguished by `_tag`) |
| Observation | `obs` |
| Location | `location` (+ tags, hierarchy) |
| Condition | `conditions` (≥2.2) / `obs` |
| AllergyIntolerance | `allergy` |
| Medication | `drug` |
| MedicationRequest | `drug_order` |
| MedicationDispense | `medication_dispense` (≥2.6) |
| ServiceRequest | `test_order` (FHIR2). The Bahmni ext switches this to all non-drug `orders` |
| DiagnosticReport | `fhir_diagnostic_report` (FHIR2 table) |
| Task | `fhir_task` (FHIR2 table) |
| Group | `cohort` |
| ValueSet | `concept` sets |
| Immunization | `obs` groups in an immunization encounter |

### LabOnFHIR module (1.3.1)

#### Packaging (from the jar)
```
labonfhir-1.3.1-SNAPSHOT.omod
├── config.xml, liquibase.xml, moduleApplicationContext.xml
├── org/openmrs/module/labonfhir/web/resources/FailedTaskResource   → REST: /ws/rest/v1/failedtask
└── lib/labonfhir-api-1.3.1-SNAPSHOT.jar
    org/openmrs/module/labonfhir/
    ├── LabOnFhirActivator          started(): enable connector, register patient-identifier FHIR system
    ├── LabOnFhirConfig             reads global properties, builds SSL context (AuthType BASIC|SSL)
    ├── FhirConfig                  Spring @Bean IGenericClient → labonfhir.lisUrl (Basic auth interceptor or mTLS HttpClient)
    ├── api/
    │   ├── LabOrderManager         GlobalPropertyListener; subscribes/unsubscribes event listeners
    │   ├── LabOrderHandler         Order/Encounter → FHIR Task (stored via FhirTaskService)
    │   ├── event/
    │   │   ├── LabCreationListener      abstract JMS listener: createLabBundle(), sendTask()
    │   │   ├── OrderCreationListener    on Order CREATED
    │   │   └── EncounterCreationListener on Encounter CREATED
    │   ├── scheduler/
    │   │   ├── FetchTaskUpdates    pulls completed Tasks + results from LIS (“OpenELIS Pull Task”, 30 s)
    │   │   └── RetryFailedTasks    re-sends failed_task rows (3600 s)
    │   ├── service/LabOnFhirService(+Impl), dao/LabOnFhirDao
    │   ├── model/FailedTask (failed_task), TaskRequest (task_request)
    │   └── fhir/OrderCreationException
    └── sql/create_trigger.sql      orders (type 3) → test_order
```

#### What the eRegister build adds (1.3.1-SNAPeRegister)

The eRegister fork (branch `feature/bonolo-prescription-push`, read from source on 2026-11-30) keeps the lab
workflow and adds two pushes to the **Bonolo Health FHIR server**. It talks to two FHIR servers:

| Spring bean | Server | Used for | Authentication |
|---|---|---|---|
| `labFhirClient` | `labonfhir.labUrl` (empty → `labonfhir.lisUrl`) | Lab orders with their Task, results from completed Tasks, retries of lab Tasks | `labonfhir.lab.userName` / `labonfhir.lab.password` (none when empty), or SSL |
| `labOrderFhirClient` | `labonfhir.lisUrl` | Bonolo prescriptions (INT-01), MedicationDispense read-back, HIV follow-up bundles, `$validate` | `labonfhir.userName` / `labonfhir.password`, or SSL. Uses its own FHIR context without FHIR2's narrative generator |

```
labonfhir-1.3.1-SNAPeRegister.omod   (additions)
├── web/controller/PrescriptionPreviewController  → GET  /ws/rest/v1/labonfhir/prescription/preview
├── web/controller/HivFollowUpController          → GET  …/labonfhir/hivfollowup/preview, POST …/dryrun, POST …/send
└── org/openmrs/module/labonfhir/api/
    ├── fhir/                     shared clean-up for the Bonolo server's write rules
    │   ├── Patients              makes a Patient meet bonolo-patient
    │   ├── Codings               systems on system-less codings; readable server errors
    │   ├── ServiceRequests       URI identifier systems, referenced contained Specimen
    │   └── BundleEntries         PUT entries with fullUrl (withdrawn prescription bundle, preview)
    ├── prescription/             Bonolo prescriptions (INT-01)
    │   ├── PrescriptionEncounterListener   on Encounter CREATED / UPDATED; hands over to the HIV follow-up push
    │   ├── CduPublicationBuilder           one Patient + MedicationRequest + Task bundle per ART drug order
    │   ├── BonoloDirectory                 finds facility, CDU and pickup point on the Bonolo server
    │   ├── PrescriptionSender              POSTs the bundles; failures → failed_task (PRESCRIPTION)
    │   ├── FetchMedicationDispenses        scheduler “Bonolo Fetch Medication Dispenses” (300 s)
    │   └── PrescriptionBundleBuilder       withdrawn design; helpers and the preview endpoint
    └── hivfollowup/              HIV Treatment and Care Follow Up 2026 bundle
        ├── HivFollowUpEncounterListener    Encounter / Obs / Order events, sends 15 s after the last one,
        │                                   then the encounter's prescription
        ├── HivFollowUpBundleBuilder        Patient, Encounters, Practitioners, Locations, Observations (+ orders)
        ├── BonoloObservationMapper         the Bonolo Health section as Observations
        ├── LabServiceRequestMapper, MedicationRequestMapper   orders (labonfhir.hivFollowUp.includeOrders)
        ├── HivFollowUpSender               $validate, dry run, POST; failures → failed_task (HIV_FOLLOW_UP)
        └── HivFollowUpConfig, IdentifierSystems, ConceptCodings
```

See [Prescription Workflow](prescription-workflow.html) and [HIV Follow-up Push](hiv-follow-up.html).

#### Components and responsibilities

| Component | Key behaviour (from bytecode) |
|---|---|
| `LabOnFhirActivator.started()` | Autowires itself, gives the daemon token to `LabOrderManager`, calls `enableLisConnector()` if `isLisEnabled()` (i.e. `labonfhir.lisUrl` non-blank). Creates or updates a `FhirPatientIdentifierSystem` named **"OpenLIS ID System"** that maps identifier type `labonfhir.openmrsPatientIdentifier.uuid` → `labonfhir.lisIdentifierSystem.url`. |
| `LabOrderManager` | A `GlobalPropertyListener` for `labonfhir.lisUrl`: if the value is set it enables the connector, if blank it disables it. `enableLisConnector()` subscribes `OrderCreationListener` to `Event.subscribe(Order.class, CREATED)` **or** `EncounterCreationListener` to `(Encounter.class, CREATED)` depending on `labonfhir.labUpdateTriggerObject`. **eRegister build:** it also switches on the prescription and HIV follow-up pushes when their settings allow. |
| `OrderCreationListener` | Reads `uuid` from the JMS `MapMessage`, loads the `Order`, calls `LabOrderHandler.createOrder(order)`, then `sendTask(task)`. Runs in a daemon thread. |
| `EncounterCreationListener` | Same, but for an `Encounter`, so one Task covers all orders in the encounter. |
| `LabOrderHandler.createOrder(Order)` | Applies the concept filter `labonfhir.orderTestUuids`, optionally adds encounter Obs as `Task.input` (type=obs.code, value=obs.value), builds a Task and **persists it locally through `FhirTaskService.create()`**. |
| `LabCreationListener.createLabBundle(Task)` | Uses FHIR2 `FhirTaskService.searchForTasks(_id=task, _include=Task:patient, Task:owner, Task:encounter, Task:based-on)` to gather resources, then adds Location, ServiceRequest supportingInfo Observations (with DISA codes) and DiagnosticReports, and wraps everything in a **transaction Bundle with PUT entries**. |
| `LabCreationListener.sendTask(Task)` | If `activateFhirPush` is on, sends `client.transaction().withBundle(bundle).execute()`. On exception it writes a `FailedTask(taskUuid, error, isSent=false)`. |
| `FetchTaskUpdates` | Polls the LIS and imports results (see [Lab Workflow](lab-workflow.html)). Stores the poll time in `task_request`. |
| `RetryFailedTasks` | For every `failed_task` row it re-reads the Task from FHIR2, rebuilds the bundle and re-POSTs the transaction. On success it sets `is_sent=true`. **eRegister build:** rows also have a type: `LAB` (re-sent to the lab system), `PRESCRIPTION` and `HIV_FOLLOW_UP` (rebuilt from current data and re-sent to the Bonolo server; key = encounter UUID). `HIV_FOLLOW_UP` rows are retried before `PRESCRIPTION` rows. |
| `FailedTaskResource` | REST resource `v1/failedtask` (OpenMRS 2.*/3.*). Read-only: `GET` list/search (`?sent=true|false`), `GET /{uuid}`. Properties: `uuid`, `taskUuid`, `error`, `isSent`, `display`. Create, update and delete throw "Unimplemented". |

#### Outbound sequence (Order trigger)

```
Clinician saves lab order (Bahmni)
   │  orders row INSERT  ──(MySQL trigger, order_type_id=3)──► test_order row
   ▼
OpenMRS Event module (JMS topic "org.openmrs.Order" CREATED)
   ▼
OrderCreationListener.processMessage(uuid) [daemon thread]
   ▼
LabOrderHandler.createOrder(order)
   ├─ concept ∈ labonfhir.orderTestUuids ?  (else skip)
   ├─ Task{ status=requested, intent=order,
   │        basedOn=[ServiceRequest/<order.uuid>], for=Patient/<patient.uuid>,
   │        owner=Practitioner/<lisUserUuid>, encounter=Encounter/<enc.uuid>,
   │        requester=Practitioner/<first encounter provider>, input=[obs…]? }
   └─ FhirTaskService.create(task)  → fhir_task row
   ▼
LabCreationListener.sendTask(task)
   ├─ createLabBundle(task)  → Bundle(type=transaction, entry.request = PUT <Type>/<id>)
   └─ IGenericClient.transaction().withBundle(bundle).execute()  ──► POST {lisUrl}  (FHIR transaction)
         └─ on error → failed_task(task_uuid, error, is_sent=false) → RetryFailedTasks (hourly)
```

#### Sending order to the Bonolo server (eRegister build)

Two pushes write to `labonfhir.lisUrl`: the [HIV follow-up bundle](hiv-follow-up.html) and the
[prescription (INT-01)](prescription-workflow.html). Lab orders go to `labonfhir.labUrl` when it is set, as on the
eRegister instance. **The HIV follow-up bundle of an encounter is sent before its prescription.**

| # | When | Sent to `lisUrl` | Started by |
|---|---|---|---|
| 1 | 15 s after the encounter's **last** event | The **HIV follow-up bundle**: `POST Bundle/$validate`, then `POST` the transaction | Encounter, Obs and Order events, combined into one send per save |
| 2 | Right after 1, in the same thread | The **prescription**: one transaction per ART drug order, one after another. Built then, from the data as saved | Encounter CREATED / UPDATED with drug orders, handed over to the HIV follow-up push |
| 3 | Every 300 s | Nothing is sent: `GET MedicationDispense` (dispensing read-back) | *Bonolo Fetch Medication Dispenses* |
| 4 | Every 3600 s | Re-sends `failed_task` rows: `HIV_FOLLOW_UP` first, then `PRESCRIPTION` | *Retry Failed Tasks* |

How the order is kept:

* `PrescriptionEncounterListener` does not send. While the HIV follow-up push runs, it hands the encounter to
  `HivFollowUpEncounterListener.sendPrescriptionAfter`, which also restarts the encounter's 15-second timer. When the
  timer fires, `HivFollowUpSender` runs first. Only when it has finished (the server has answered) is
  `PrescriptionSender` called. A prescription therefore goes about 15 s after the save, not within seconds.
* "First" means **attempted first**. If the HIV follow-up bundle is skipped (no Bonolo Health section), refused by
  `$validate`, fails or is only written to a file (dry run), the prescription is still sent. A failed HIV follow-up
  bundle is retried from `failed_task` on its own.
* When the HIV follow-up push is off (`labonfhir.hivFollowUp.activate = false`, or its configuration failed the start-up
  check), prescriptions are sent at once, as before.
* A prescription waiting in the 15-second window is lost if the module stops then (logged as a warning, not stored in
  `failed_task`). Saving the encounter again sends it.

Inside a bundle the entry order does not matter: a FHIR server processes a transaction by method (DELETE, POST, PUT,
GET) and resolves `urn:uuid` references across the whole bundle. The entries are written as:

* **HIV follow-up:** Patient (`POST`, `ifNoneExist`), Practitioner, Location, Encounter, Medication, ServiceRequest,
  Task, MedicationRequest, Observation, each a `PUT` by id. Medication and ServiceRequest only with
  `labonfhir.hivFollowUp.includeOrders = true`.
* **Prescription:** Patient, MedicationRequest, Task, each a `POST` with `ifNoneExist`.

Both bundles create the Patient only if no Patient has its eRegister ID, so whichever arrives first creates it and the
other reuses it. Sending the HIV follow-up bundle first also means the prescription normally finds the Patient already
there, which removes the race in which two bundles arriving together could each create one.

#### Inbound sequence (results)

```
Scheduler "OpenELIS Pull Task" (FetchTaskUpdates, every 30 s)
   ▼
GET {lisUrl}/Task?identifier=http://fhir.openmrs.org/ext/task/identifier|
                 &status=completed&_lastUpdated=ge<last poll>&_lastUpdated=le<now>   (+ follow "next" links)
   ▼  for each Task in the bundles
FhirTaskService.get(task.identifier[0].value)   → local OpenMRS Task
   ├─ copy status
   └─ for each output (DiagnosticReport reference):
        GET {lisUrl}/DiagnosticReport?_id=<id>&_include=DiagnosticReport:result&_include=DiagnosticReport:subject
        ├─ for each Observation: set encounter + basedOn → FhirObservationService.create()  → obs
        │     └─ if HIV VL (LOINC 20447-9 / DISA HIVVL-*), derive Lesotho VL obs
        │        (HIVTCVLReturnDate, HIVTCVLResult, HIVTCVLDATAAbnormal, HIVTCVL "<20" / ">=20" / "Undetectable")
        ├─ DiagnosticReport.result = new obs refs, encounter = task.encounter → FhirDiagnosticReportService.create()
        └─ task.addOutput(DiagnosticReport/<id>)
   ▼
FhirTaskService.update(task)  ;  task_request(request_date = now)
```

### Bahmni FHIR2 Additional Extension

```
api/src/main/java/org/bahmni/module/fhir2addlextension/
├── api/providers/      @R4Provider HAPI providers (new + subclasses of FHIR2 providers)
├── api/service(/impl)  Bahmni services (Appointment, EpisodeOfCare, DocumentReference, ImagingStudy,
│                       DiagnosticReport(+Bundle), ConsultationBundle, ServiceRequest, Condition, ValueSet …)
├── api/translator(/impl) OpenMRS ⇄ FHIR translators incl. extensions under http://fhir.bahmni.org/ext/…
├── api/dao(/impl)      Hibernate DAOs (ServiceRequest on `orders`, DocumentReference, ImagingStudy, …)
├── api/validators      Bundle/Encounter/ServiceRequest/DiagnosticReport validators
├── api/domain          ConsultationBundle, DiagnosticReportBundle (custom @ResourceDef Bundles)
├── advice/FhirEncounterSaveAdvice   AOP after-returning on FHIR encounter save → atom-feed "Encounter" event
├── interceptor/        FhirAuthExceptionHandlingInterceptor (registered on the FHIR server)
└── spring/             AOP + module configuration
```

The pattern is the same as FHIR2 (Provider → Service → Translator/DAO). New providers are registered in the
same HAPI server because they carry `@R4Provider`. Where a Bahmni provider **extends** a FHIR2 provider
(e.g. `BahmniServiceRequestFhirR4ResourceProvider extends ServiceRequestFhirResourceProvider`), its methods are added to or override
the FHIR2 handlers for that resource type (e.g. extra `@Search` signatures, `@Create` on MedicationRequest/ServiceRequest).
