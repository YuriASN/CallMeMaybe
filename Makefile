FLAKE8_EXCLUDES = --exclude=llm_sdk,.venv
MYPY_EXCLUDES = --exclude "(^|/)(llm_sdk|\.venv)(/|$$)"

install:
	uv sync

run:
	uv run -m src

debug:
	uv run python -m pdb -m src

clean:
	@find . -type d \( -name '.mypy_cache' -o -name '__pycache__' \) \
	-print -exec rm -rf {} +
	-rm -rf prog_cache

lint:
	-uv run flake8 $(FLAKE8_EXCLUDES) .
	-uv run mypy --warn-return-any --warn-unused-ignores \
	--ignore-missing-imports --disallow-untyped-defs --check-untyped-defs \
	$(MYPY_EXCLUDES) .

lint-strict:
	-uv run flake8 $(FLAKE8_EXCLUDES) .
	-uv run mypy --strict $(MYPY_EXCLUDES) .