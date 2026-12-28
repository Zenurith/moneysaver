// Practice components shared by every lesson.
//
// Quiz question:
//   <fieldset data-answer="0" data-why="Shown when right." data-hint="Shown when wrong.">
//     <legend>Question</legend>
//     <div class="choices"><button>...</button></div>
//   </fieldset>
//
// Typed command: call commandCheck(formElement, check), where check(text)
// returns a list of problems. An empty list means it is right.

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
      problems.length === 0 ? 'Right. That command would work as typed.' : problems[0]);
  });
}
