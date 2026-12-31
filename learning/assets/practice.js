// Practice components shared by every lesson.
//
// Quiz question:
//   <fieldset data-answer="0" data-why="Shown when right." data-hint="Shown when wrong.">
//     <legend>Question</legend>
//     <div class="choices"><button>...</button></div>
//   </fieldset>
//
// Typed command: call commandCheck(formElement, check), where check(text)
// returns a list of problems. An empty list means it is right. Put the message
// for a right answer in data-right on the form. checkDockerRun builds a check
// for a docker run command.

function showFeedback(parent, right, text) {
  let line = parent.querySelector('.feedback');
  if (!line) {
    line = document.createElement('p');
    line.setAttribute('role', 'status');
    parent.append(line);
  }
  line.className = 'feedback ' + (right ? 'right' : 'wrong');
  line.textContent = text;
}

for (const question of document.querySelectorAll('fieldset[data-answer]')) {
  const buttons = [...question.querySelectorAll('button')];
  buttons.forEach((button, index) => {
    button.type = 'button';
    button.addEventListener('click', () => {
      const right = index === Number(question.dataset.answer);
      buttons.forEach((other) => other.classList.remove('right', 'wrong'));
      button.classList.add(right ? 'right' : 'wrong');
      showFeedback(question, right,
        right ? 'Right. ' + question.dataset.why : 'Not quite. ' + question.dataset.hint);
    });
  });
}

function commandCheck(form, check) {
  form.addEventListener('submit', (event) => {
    event.preventDefault();
    const problems = check(form.querySelector('input').value.trim());
    showFeedback(form, problems.length === 0,
      problems.length === 0 ? form.dataset.right : problems[0]);
  });
}

function checkDockerRun({ image, name, computerPort, containerPort }) {
  return (text) => {
    const words = text.split(/\s+/);
    if (words[0] !== 'docker' || words[1] !== 'run') return ['Start with docker run.'];
    const imageAt = words.indexOf(image);
    if (imageAt < 0) return ['Which image should it start? Add its name and tag.'];
    if (imageAt !== words.length - 1) {
      return ['Put the image last. Anything after it is passed to the container, not to Docker.'];
    }

    const given = {};
    const flags = words.slice(2, imageAt).join(' ')
      .replace(/(^|\s)(-p|--publish|--name)[ =](\S+)/g, (_, space, flag, value) => {
        given[flag === '--name' ? 'name' : 'ports'] = value;
        return ' ';
      })
      .split(/\s+/).filter(Boolean);
    const isBackground = (flag) => flag === '-d' || flag === '--detach';

    const problems = [];
    if (!flags.some(isBackground)) {
      problems.push('It would take over your terminal. Which option runs it in the background?');
    }
    if (given.ports === `${containerPort}:${computerPort}`) {
      problems.push('The ports are the wrong way round. Your computer comes first.');
    } else if (given.ports !== `${computerPort}:${containerPort}`) {
      problems.push('Check the ports: -p, then your computer, a colon, and the container.');
    }
    if (given.name !== name) problems.push(`The container should be named ${name}.`);
    const unknown = flags.find((flag) => !isBackground(flag));
    if (unknown) problems.push('This part is not needed here: ' + unknown);
    return problems;
  };
}
