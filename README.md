# Wisecow — Kubernetes Deployment with GitOps and TLS

AccuKnox DevOps Trainee Practical Assessment — Problem Statement 1

Implemented a containerized deployment of the Wisecow application
on a two-node Kubernetes cluster, with automated image publishing,
GitOps-based continuous deployment and TLS-secured application access.

## Implementation Status

| Requirement | Status |
|---|---|
| Dockerization | Completed |
| Kubernetes deployment | Completed |
| Kubernetes service | Completed |
| Automated image build and push | Completed |
| Continuous deployment (Challenge) | Completed |
| TLS implementation (Challenge) | Completed |

## Architecture

```mermaid
flowchart TD
    A[Developer] -->|Git push| B[GitHub Repository]
    B --> C[GitHub Actions]
    C --> D[Build and Smoke Test]
    D --> S[Trivy Security Gate]
    S --> E[GitHub Container Registry]
    E --> F[Update Image Digest in Git]
    F --> B

    subgraph Kubernetes Cluster
        G[Argo CD]
        H[Wisecow Deployment]
        I[Wisecow Pod 1]
        J[Wisecow Pod 2]
        K[ClusterIP Service]
        L[Traefik Ingress]
        M[TLS Secret]

        G -->|Reconcile| H
        H --> I
        H --> J
        L --> K
        K --> I
        K --> J
        M -.-> L
    end

    B -->|Watch manifests| G
    E -.->|Image pull| H
    N[Client] -->|HTTPS| L
```

## Technology Stack

| Technology | Purpose |
|---|---|
| Docker | Application containerization |
| Kubernetes / K3s / k3d | Local container orchestration |
| GitHub Actions | Continuous integration |
| GitHub Container Registry | Container image storage |
| Argo CD | GitOps continuous deployment |
| Kustomize | Kubernetes manifest management |
| Traefik | Ingress and TLS termination |
| OpenSSL | Certificate generation |
| Bash | Application and setup scripting |

## Repository Structure

```text
.
├── .github/workflows/ci-cd.yaml
├── gitops/
│   └── application.yaml
├── k8s/
│   ├── deployment.yaml
│   ├── namespace.yaml
│   ├── service.yaml
│   ├── ingress.yaml
│   ├── ingress-http.yaml
│   ├── middleware.yaml
│   └── kustomization.yaml
├── scripts/
│   ├── generate_tls.sh
│   └── scan_image.sh
├── Dockerfile
├── .dockerignore
├── .gitignore
├── wisecow.sh
├── LICENSE
└── README.md
```

## Running Locally with Docker

```bash
docker build -t wisecow:local .

docker run --rm -p 127.0.0.1:4499:4499 wisecow:local
```

Access the application at http://localhost:4499.

## Kubernetes Deployment

### Prerequisites

- Docker
- k3d
- kubectl
- Git
- Bash
- OpenSSL

The implementation was tested using k3d v5.9.0,
Kubernetes v1.35.5 and kubectl v1.35.5.

### 1. Clone the repository

```bash
git clone https://github.com/bhuvanexplore/accuknox-devops-assessment.git
cd accuknox-devops-assessment
```

### 2. Create the Kubernetes cluster

```bash
k3d cluster create wisecow \
  --servers 1 \
  --agents 1 \
  -p "127.0.0.1:8080:80@loadbalancer" \
  -p "127.0.0.1:8443:443@loadbalancer" \
  --wait
```

### 3. Configure TLS

```bash
kubectl apply -f k8s/namespace.yaml

bash scripts/generate_tls.sh
```

The script generates a local certificate authority,
a server certificate and a Kubernetes TLS Secret.

Generated certificates and private keys are excluded
from version control.

### 4. Install Argo CD

```bash
kubectl create namespace argocd

kubectl apply -n argocd \
  --server-side --force-conflicts \
  -f https://raw.githubusercontent.com/argoproj/argo-cd/v3.6.6/manifests/install.yaml
```

Check that the Argo CD components are running:

```bash
kubectl get pods -n argocd
```

### 5. Deploy through GitOps

```bash
kubectl apply -f gitops/application.yaml
```

Argo CD automatically reconciles the Kubernetes resources
with the manifests stored in the GitHub repository.

```bash
kubectl get applications -n argocd

kubectl rollout status deployment/wisecow \
  -n wisecow --timeout=180s

kubectl get all -n wisecow
```

### Alternative: Manual deployment

For testing without Argo CD, complete cluster and TLS setup,
then deploy using:

```bash
kubectl apply -k k8s/
```

## CI/CD Pipeline

The GitHub Actions workflow executes on pushes to main
and supports manual workflow dispatch.

### Continuous Integration

1. Validate Bash syntax.
2. Build the Docker image.
3. Start a temporary test container.
4. Perform an HTTP smoke test.
5. Verify non-root container execution.
6. Scan the image with Trivy and enforce vulnerability gates.
7. Publish the image to GHCR with a commit SHA tag.

### Continuous Deployment

1. Retrieve the published image digest.
2. Update the Kubernetes deployment manifest.
3. Commit the updated image reference to GitHub.
4. Argo CD detects the manifest change.
5. Kubernetes performs a rolling deployment.

Images are referenced using immutable SHA-256 digests
rather than mutable latest tags.

GitHub Actions does not require direct access to the
Kubernetes API or stored cluster administrator credentials.

[Successful GitOps workflow](https://github.com/bhuvanexplore/accuknox-devops-assessment/actions/runs/49025966253)

[End-to-end automated rollout workflow](https://github.com/bhuvanexplore/accuknox-devops-assessment/actions/runs/49030649289)

## Security Controls

- Non-root container execution using UID 10001.
- Linux capabilities dropped.
- Privilege escalation disabled.
- RuntimeDefault seccomp profile.
- Automatic service account token mounting disabled.
- Container CPU and memory resource constraints.
- Readiness and liveness probes.
- Digest-pinned deployment images.
- Scoped GitHub Actions token permissions.
- TLS certificate and hostname verification.
- HTTP-to-HTTPS redirection.
- Private keys excluded from Git.

## TLS Verification

Test HTTPS without disabling certificate verification:

```bash
curl -i --max-time 15 \
  --cacert certs/ca.crt \
  --resolve wisecow.local:8443:127.0.0.1 \
  https://wisecow.local:8443
```

Verify HTTP-to-HTTPS redirection:

```bash
curl -sS -D - -o /dev/null \
  --resolve wisecow.local:8080:127.0.0.1 \
  http://wisecow.local:8080
```

Verify the TLS certificate and hostname:

```bash
openssl s_client \
  -connect 127.0.0.1:8443 \
  -servername wisecow.local \
  -CAfile certs/ca.crt \
  -verify_hostname wisecow.local \
  -verify_return_error \
  -brief </dev/null
```

## Validation Results

The following results were observed during implementation:

| Test | Result |
|---|---|
| Docker image build | Passed |
| Non-root container execution | UID 10001 |
| Kubernetes nodes | 2 Ready |
| Application replicas | 2/2 Ready |
| Repeated HTTP requests | 5/5 successful |
| GitHub Actions build and publish | Passed |
| Automated manifest update | Passed |
| Argo CD synchronization | Synced and Healthy |
| Automated deployment | Image digest change verified |
| HTTPS response | HTTP/2 200 |
| HTTP redirection | HTTP 301 |
| Negotiated TLS protocol | TLS 1.3 |
| Certificate verification | OK |
| Cluster recovery after shutdown | Passed |

## Design Decisions and Limitations

- k3d provides a reproducible Kubernetes environment
  without requiring paid cloud infrastructure.
- Argo CD provides pull-based deployment automation,
  avoiding direct exposure of the Kubernetes API.
- TLS is terminated at Traefik. Internal traffic between
  Traefik and Wisecow uses HTTP.
- The certificate is signed by a locally generated CA,
  rather than a publicly trusted certificate authority.
- The Kubernetes cluster runs locally and must be running
  for continuous deployment and application access.
- The original Bash and Netcat application is suitable for
  this demonstration but is not a production HTTP server.

## Attribution

Original Wisecow application:
https://github.com/nyrahul/wisecow

The original Apache 2.0 license is retained.

Containerization, Kubernetes configuration, CI/CD,
GitOps and TLS implementation: Bhuvaneshwar C.

## Implementation Evidence

### Automated CI/CD Pipeline

![CI/CD Pipeline](docs/screenshots/01-ci-cd-pipeline.png)

### Argo CD Application Dashboard

![Argo CD Dashboard](docs/screenshots/02-argocd-dashboard.png)

### Kubernetes Deployment Verification

![Deployment Verification](docs/screenshots/03-deployment-verification.png)

### TLS and HTTPS Verification

![TLS Verification](docs/screenshots/04-tls-verification.png)

## DevSecOps Security Gate

The CI pipeline scans the built container image using a
digest-pinned Trivy scanner before publishing to GHCR.

The policy blocks all critical findings and high-severity
findings with available fixes. Unfixed high-severity findings
are reported without suppression and require ongoing review.

### Vulnerability assessment

| Image | High | Critical |
|---|---:|---:|
| Debian 12 original baseline | 30 | 1 |
| Debian 13 patched candidate | 51 | 0 |

At the time of testing, the Debian 13 candidate had no
critical findings and no high-severity findings with
available fixes. Both security gates passed.

These results are point-in-time observations, not a guarantee
that the image is vulnerability-free.

### Additional controls

- GitHub Actions checkout pinned to a full commit SHA.
- Trivy container pinned to an immutable image digest.
- Kubernetes manifest rendering validated in CI.
- Full HIGH and CRITICAL findings retained in workflow logs.
- Scanner runs without access to the Docker socket.

Run the security gate locally:

```bash
docker build --pull -t wisecow:local .
bash scripts/scan_image.sh wisecow:local
```

## Pod Recovery Verification

A running Wisecow pod was deliberately deleted.
Kubernetes automatically created a replacement,
restoring the deployment to two healthy replicas.

All five subsequent HTTPS requests returned HTTP 200.
A transient HTTP 502 was observed during earlier verification;
the recovery test does not establish zero downtime.

[Successful DevSecOps workflow](https://github.com/bhuvanexplore/accuknox-devops-assessment/actions/runs/50167299297)

## Related Assessment

[Problem Statement 2 — S3 Backup and Log Analysis](https://github.com/bhuvanexplore/accuknox-devops-scripts)
