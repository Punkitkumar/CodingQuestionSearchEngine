CodingQuestionSearchEngine — run instructions

If `apt update` fails with Docker Signed-By conflicts, run the helper script in this repo to either disable the Docker apt source (fast) or rebuild it (fix).

From the repository root:

1) Fast: disable Docker apt source so apt works immediately

$ sudo bash ./scripts/fix_docker_apt.sh disable

$ sudo apt update
$ sudo apt install -y redis-server
$ sudo systemctl enable --now redis-server
$ ./start.sh

2) Fix: rebuild Docker apt key/source (if you want Docker)

$ sudo bash ./scripts/fix_docker_apt.sh fix
$ sudo apt install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin
$ sudo systemctl enable --now docker
$ ./start.sh

Manual run (without start.sh):

1) Activate virtualenv:

$ source .venv/bin/activate

2) Start retrieval service:

$ cd services/retrieval_api
$ uvicorn main:app --reload --port 8000

3) Start RAG service (new terminal):

$ cd services/rag_service
$ uvicorn main:app --reload --port 8001

4) Start gateway (new terminal):

$ cd services/gateway
$ AGENT_URL="http://localhost:8001/rag" uvicorn main:app --reload --port 8004
