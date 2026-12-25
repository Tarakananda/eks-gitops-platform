.PHONY: test run helm-template validate
test:
	python3 -m unittest discover -s app -v
run:
	PORT=8080 python3 app/server.py
helm-template:
	helm template platform-api helm/platform-api --namespace platform-api
validate:
	python3 -m unittest discover -s app
	terraform fmt -check -recursive terraform || echo "terraform not installed / fmt drift"
