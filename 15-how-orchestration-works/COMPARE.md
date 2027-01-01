# Five names, one page

All five do the same job: you write a wish, something counts, and it repairs the difference. All five start the same kind of image, the one that you build with Docker.

| | Docker Swarm | Kubernetes | Amazon ECS | Azure | OpenShift |
|---|---|---|---|---|---|
| **From** | Docker, inside Docker Engine | Open source (CNCF) | Amazon | Microsoft | Red Hat, built on Kubernetes |
| **The wish** | A Compose file, `docker stack deploy` | YAML files, `kubectl apply` | A task definition (JSON) and a service | Container Apps: an app with its settings. AKS: like Kubernetes | Like Kubernetes, with `oc` or `kubectl` |
| **One copy is a ...** | task | pod | task | replica (Container Apps), pod (AKS) | pod |
| **The guard is a ...** | service | deployment | service | Container Apps itself, or a deployment (AKS) | deployment |
| **One address for the readers** | Routing mesh: the same port on every server | service, plus an ingress or a gateway for the outside | A load balancer | Ingress, built in (Container Apps). Like Kubernetes (AKS) | route |
| **Who runs the guard?** | You | You, or a cloud that you rent it from | Amazon | Microsoft | You, or Red Hat together with a cloud |
| **Who looks after the servers?** | You | You, or partly the cloud | Fargate and Managed Instances: Amazon. EC2: you | Container Instances and Container Apps: Microsoft. AKS Standard: you. AKS Automatic: Microsoft | You, or the managed service |
| **A dead server** | New copies after some seconds (about 20 in our test) | After about 5 minutes, and you can change it | The service starts new tasks | The platform starts new copies (not for a single Container Instance) | Like Kubernetes |
| **Fits when ...** | You have a few servers, and you know Docker | Many teams, and you need its many tools | You are at Amazon already, and do not want to learn Kubernetes | You are at Microsoft already: begin with Container Apps | You have strict rules, own data centres, and want one company to call |
| **Think about** | Fewer extra tools than Kubernetes | A lot to learn and to look after | A task definition works only on ECS | Three products: choose the step first | The price, and images that want to be root do not start |

**Azure has three steps:** Container Instances (one container or a small group, for a short job), Container Apps (it keeps copies running, and can go down to zero), and AKS (real Kubernetes).

## Three questions for every new name
1. Where do I write the wish?
2. Who counts?
3. Where does my data live? **An orchestrator moves containers. It does not move your data.**

## Do I need one at all?
One server with Compose is enough when a lost hour costs less than more servers, one machine is big enough, and nobody needs the app at night. Then have four things: a message when it is down, a second machine, a backup that came back once, and a runbook that somebody else has tried.

Sources, read on 2027-01-01: the documentation of [Docker](https://docs.docker.com/engine/swarm/), [Kubernetes](https://kubernetes.io/docs/concepts/overview/), [Amazon ECS](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/Welcome.html), [Azure](https://learn.microsoft.com/en-us/azure/container-apps/compare-options) and [OpenShift](https://www.redhat.com/en/technologies/cloud-computing/openshift). Products change: look again before you decide.
