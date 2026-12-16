*This project has been created as part of the 42 curriculum by ysantos-*

## Description

This project develops a function calling system, using the functions provided to solve a prompt. It helps choosing the best function to solve the prompt using a Large Language Model *(LLM)* that was constrained to give the result in a valid json file.  
Small models like the default of this project [Qwen/Qwen3-0.6B](https://huggingface.co/Qwen/Qwen3-0.6B) *(used through the `llm_sdk` package provided by 42)* are good to generate an output in human language but bad at producing structured or machine executable outputs. LLM constraining is a method that guides the LLM response, helping to keep the json structure.  

## Instructions

For this project we have a makefile that already handles all the dependencies and run the program, clean the cache and do the checks (flake8 and mypy).  
```bash
make install
# Creates a virtual environment installing all the dependencies there using 'uv'.
```

*On 42's PCs we don't have enough space for this project, so we have to install setting the cache location to sgoinfre along with huggingface's cache. Run it from a folder inside sgoinfre (or change `prog_cache` for a path there), and export `HF_HOME` before running so the model is downloaded there too.*

```bash
mkdir -p prog_cache/uv prog_cache/huggingface
export HF_HOME=prog_cache/huggingface
uv sync --cache-dir prog_cache/uv
```

```bash
make run
# Runs the main on the virtual environment using 'uv'.
```

```bash
make debug
# Runs the main inside the python debugger (pdb).
```

```bash
make clean
# Recursively removes the cache from mypy and python, printing what was removed. Also removes the 'prog_cache' folder.
```

```bash
make lint
# Runs flake8 and mypy on the files, except for the venv and llm_sdk directories.
```

```bash
make lint-strict
# Same as above but with the strict flag.
```

### Input and output files

By default the program uses the following files:  
- Functions definitions: `data/input/functions_definition.json`  
- Prompts: `data/input/function_calling_tests.json`  
- Output: `data/output/function_calling_results.json`  

Any of them can be changed with the flags `--functions_definition`, `--input` and `--output`. The `data` directory must exist and have writing permission, the `output` directory inside it is created if missing. If a custom output is passed, its directory must already exist.  

The functions definitions must have exactly the keys `name`, `description`, `parameters` and `returns`, and each parameter can only have the `type` key:  
```json
[
    {
        "name": "fn_add_numbers",
        "description": "Add two numbers together and return their sum.",
        "parameters": {
            "a": {"type": "number"},
            "b": {"type": "number"}
        },
        "returns": {"type": "number"}
    }
]
```

The prompts must have only the `prompt` key:  
```json
[
    {"prompt": "What is the sum of 2 and 3?"}
]
```

## Resources

- [Qwen/Qwen3-0.6B](https://huggingface.co/Qwen/Qwen3-0.6B): Model used by default.  
- [Hugging Face - Text generation strategies](https://huggingface.co/docs/transformers/main/en/generation_strategies): How the next token is chosen from the logits.  
- [Efficient Guided Generation for Large Language Models](https://arxiv.org/abs/2307.09702): Paper behind constrained decoding with structured outputs.  
- [Python json module](https://docs.python.org/3/library/json.html): Used to validate and export the results.  
- [uv documentation](https://docs.astral.sh/uv/): Dependency management and virtual environment.  

Ironically, AI was used as my resource to explain how a LLM works.  
Asked for an extensive explanation behind the LLM calls and what the tokens can really be regardless of the model being used.  
It was also used to review the code against this README, pointing what was outdated, and to help updating it.  

## Algorithm explanation

Before anything, the `"` in the prompts are escaped so they don't break the json, and empty prompts are skipped.  
Working prompt by prompt, the program writes the beginning of the dict with the *prompt* key already filled and the *name* key already started with `"name": "`. Before that a small prompt followed by the functions definitions *(only name and description)* are provided so it knows where to look for. The small prompt also tells the LLM to answer `null` if no function can solve the prompt.  
For each token, the logits are constrained: the highest logit is taken and, if the decoded token isn't part of the functions names *(or isn't `null`)*, that logit is set to the minimum and the next highest is tried. Once a `",` is found, the program stops the LLM calls. If `null` was found instead, the prompt is skipped and doesn't go to the output.  
With the name found, the program adds the *parameters* key and the first parameter name already filled, adding a `"` if the parameter is a string. This time instead of passing all function definitions, only the function of the name provided before is passed, and the LLM only fills the value. When a `,` closes a value, the program writes the next parameter name, and so on until the last one, then the LLM calls stop and a `}` is added if needed.  
For numeric parameters the logits are constrained to only digits, a `-` at the beginning, `.`, `,`, `}` or `null`. If the best token is a whitespace the value becomes `null`, and after 50 digits the number is closed.  
After each prompt is solved, the string is converted to a dict and added to the list.

## Design decisions

Although LLMs works with strings, I decide to use the list of dicts through most of the program. That way I could access and convert only a single function definition when getting the parameters, and with that reduce the amount of tokens used on the LLM improving its performance.  
The conversion of the string to dict done for each prompt -instead of creating a list as a string- was done so that we can find if that prompt is a valid json and if not just ignore it. Even during usage only the needed information on the definitions are passed.  
The parameters names are written by the program instead of the LLM, since they are already known from the definition. That way the LLM can't create, skip or rename parameters.  

An extra step was done where the module can also take function definitions and prompts directly or passing the file name. On a hierarchy it goes from a parameter passed to the module, to the system args and by last the default files. This was done so that the module can be used by other programs that might have the data instead of always using files. The model can also be changed passing `model_name` to `run_prompts()`.  

## Performance analysis

The way the constraining was done it makes the json structure and content very reliable. If a json still ends up invalid, the error is printed and the prompt is counted as a fail. If a prompt asks for something that doesn't have a function for it, the LLM answers `null` and that prompt is not added to the output.  
At the end two bars are printed: **Json constraining**, the percentage of valid jsons from the prompts that got a function, and **Prompts solved**, the percentage of valid jsons from all the prompts.  
By restricting the name to tokens of the functions names and passing only 1 function for the parameters, we use less tokens and therefore process everything faster.  
During tests the parameters passed for the LLM were reduced to make everything faster:  
- Function name: The LLM receives only the function name and description to choose which function will be the best for use.  
- Function parameters: In that case only the definitions of the function previously chosen will be passed. And the parameter name is already filled, having the LLM to fill only its value.  

After those changes the processing time was reduced in about 40% compared to passing the complete definitions on every call.  

## Challenges faced:

- **source_string**: The string was being changed by the LLM when it was passed as a parameter of a function. To solve it, the opening `"` of string parameters is already written by the program and the full prompt is right before it on the input, so the LLM only continues the value copying it from the prompt.  
- **numeric values**: Numeric values were being added as a string. Used constrained code where it sees if the parameter type is a numeric value (int, float, number) and leave the higher logits of only digits.  
- **eternal '0'**: Some numbers were getting an endless loop of `0`. A maximum of 50 digits was added, closing the parameters once reached.  
- **quotes on prompts**: Prompts with `"` were breaking the json. They are now escaped before running the LLM.  
- **prompts without a function**: The LLM was always choosing a function, even when none could solve the prompt. Now it can answer `null` and those prompts are removed from the output.  
- **known issue**: Something on `get_name` is still affecting the answer of `get_parameters`, still need to figure out why.  

## Testing Strategy

To validate the output, the *json* module is used to convert the LLM output to a dict. If an error is encountered, the program prints the error, but keeps running the next prompts. I used a wrapper (`time_it`) to keep track of how long it took for the LLM to find the name and the parameters, and with that figured out what's the best solution for all the prompts.  
The input files are also validated before running the LLM, checking for missing or extra keys on the definitions and prompts.  
The success bars at the end were used to compare the results between changes, and `make lint` / `make lint-strict` to keep the code checked with flake8 and mypy.  

## Example usage:

Running with the default files:  
```bash
make run
```

Running with custom files:  
```bash
uv run -m src --functions_definition data/input/functions_definition.json --input data/input/function_calling_tests.json --output data/output/my_results.json
```

Using as a module:  
```python
from src import function_finder as find

definitions = [{
    "name": "fn_add_numbers",
    "description": "Add two numbers together and return their sum.",
    "parameters": {"a": {"type": "number"}, "b": {"type": "number"}},
    "returns": {"type": "number"}
}]
prompts = [{"prompt": "What is the sum of 2 and 3?"}]

data = find.get_data(definitions, prompts, None)  # None uses the default output
result = find.run_prompts(*data)
find.export_result(result, data[2])
```

Output on the terminal for each prompt:  
```
Running prompt: 'What is the sum of 2 and 3?'
function name found in 0.85s... function parameters found in 0.42s... valid json.
```

Output file:  
```json
[
    {
        "prompt": "What is the sum of 2 and 3?",
        "name": "fn_add_numbers",
        "parameters": {"a": 2.0, "b": 3.0}
    }
]
```
