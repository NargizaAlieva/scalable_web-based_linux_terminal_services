# AI Usage

This document describes only my own AI usage for my contribution as Mounir Smai. It does not describe the work of the whole team. Other team members are responsible for documenting their own AI usage separately if they used AI.

I used AI tools during development, but not as a replacement for the actual implementation and testing work.

AI tools used:

- OpenAI ChatGPT (GPT-5.5)
- OpenAI Codex

I mainly used AI as a development assistant for repetitive or confusing parts of the project. For example, I used it to create first drafts of Docker Compose files, Kubernetes manifests, CI/CD workflow examples and shell test scripts. I also used it to explain Kubernetes, Docker and Gitea concepts when I was stuck, and to help improve the structure of the documentation.

The generated output was only a starting point. I manually reviewed every generated file before using it. I also manually executed every Docker Compose and Kubernetes command, tested the deployments myself, and checked the result in the cluster.

When something failed, I copied the error output into ChatGPT or Codex and used the answer as a suggestion. I decided myself which suggestions made sense to apply. In several places I manually corrected configuration mistakes, improved YAML files, changed README wording and reorganized the documentation.

The final implementation of my part was manually verified before committing. AI helped speed up drafting and debugging, but the implementation choices, testing, corrections and final validation stayed my responsibility.
