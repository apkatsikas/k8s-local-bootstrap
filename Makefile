CLUSTER_NAME := kind-app

create-cluster:
	kind get clusters | grep -q "^$(CLUSTER_NAME)$$" || kind create cluster --name $(CLUSTER_NAME) --config kind-cluster/kind.yaml

init: create-cluster
	helmfile -l tier=platform sync

# Updates package-lock.json without needing Node installed locally.
# Run manually when adding or updating npm dependencies.
install-node-modules:
	docker run --rm \
		-v $(PWD)/src:/app \
		-w /app \
		node:24-alpine \
		npm install

build:
	docker build -t api:dev .

deploy:
	kind load docker-image api:dev --name $(CLUSTER_NAME)
	helmfile -l tier=app sync
# api:dev tag never changes, so helm won't restart pods on upgrade — force it.
	kubectl rollout restart deployment/api -n api
	kubectl rollout status deployment/api -n api --timeout=60s

lint:
	prettier --check "**/*.yaml"
	yamllint .
	helm lint charts/infra
	helm lint charts/api

fmt:
	prettier --write "**/*.yaml"

logs:
	kubectl logs -n api -l app=api -f

status:
	kubectl get pods,svc,gateway,httproute -n api

all:
	$(MAKE) -j2 init build
	$(MAKE) deploy

delete-cluster:
	kind delete cluster --name $(CLUSTER_NAME)
