# rdicidr on Amazon EKS

**rdicidr** is a browser-based IPv4 CIDR calculator. Enter an address and prefix length to see the netmask, network and broadcast addresses, and usable host range. The calculator can also split a network into smaller subnets. React performs the calculations in the browser, and Nginx serves the static files built by Vite. [Calculator source](codebase/rdicidr-0.1.0/src/lib/ipv4.js)

## Run locally

From the repository root, use Node.js 24 and start the development server.

```sh
cd codebase/rdicidr-0.1.0
npm ci --ignore-scripts
npm start
```

Open [localhost on port 3000](http://localhost:3000). To run the same checks as CI, use the following commands from the app directory. The production build writes to `build/`.

```sh
npm audit --audit-level=high
npm run prettier
npm run lint
npm test
npm run build
```

## EKS architecture

The `main` branch contains the application and its CI pipeline. The diagram shows the deployment design defined on `feature-deploy-eks`. That branch contains the Terraform configuration, hardened Kubernetes manifests, and release workflow. [EKS deployment guide](https://github.com/malsgts/rdicidr-eks/blob/feature-deploy-eks/README.md)

```mermaid
flowchart TB
    browser["Browser · IPv4 calculations"]
    build["GitHub Actions · build and scan"]
    runner["Deployment runner · kubectl"]
    ecr["Amazon ECR"]

    subgraph vpc["AWS VPC · two availability zones"]
        lb["Public subnets · Classic Load Balancer"]
        api["EKS API · private endpoint by default"]
        subgraph workers["Private subnets · EKS managed nodes"]
            svc["Node port of rdicidr-service"]
            pods["Nginx pods · static React app"]
            svc -->|"HTTP to pod port 443"| pods
        end
    end

    browser -->|"HTTPS 443 · ACM certificate"| lb
    lb -->|"HTTP"| svc
    build -->|"Push scanned image"| ecr
    build -->|"Pass published digest"| runner
    runner -->|"Patch rdicidr Deployment"| api
    api -.->|"Deployment rollout"| pods
    ecr -.->|"Image pulled by worker nodes"| pods
```

**Request path.** The load balancer terminates TLS and forwards HTTP through the Kubernetes LoadBalancer Service's node port. Nginx listens on port 443 inside the pod. The namespace's network policies allow application traffic from the VPC and deny pod egress. [Service](https://github.com/malsgts/rdicidr-eks/blob/feature-deploy-eks/k8s/service.yaml) · [Network policies](https://github.com/malsgts/rdicidr-eks/blob/feature-deploy-eks/k8s/networkpolicy.yaml)

**Release path.** GitHub Actions uses separate AWS roles through OpenID Connect (OIDC). The build job pushes the scanned image to ECR and attests its software bill of materials and build provenance. The deployment runner uses the published digest to update the named Deployment in the `rdicidr` namespace. The workflow requires execution from `main`, the repository variable `AWS_DEPLOYMENT_ENABLED=true`, and a runner with network access to the EKS API. [Release workflow](https://github.com/malsgts/rdicidr-eks/blob/feature-deploy-eks/.github/workflows/cd.yaml) · [Terraform configuration](https://github.com/malsgts/rdicidr-eks/tree/feature-deploy-eks/infra/terraform)
