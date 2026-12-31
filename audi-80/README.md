# Audi 80 в 3D

Седан Audi 80 поколения B4, 1993 год: модель, которую можно крутить в браузере.
После слияния с `main` страница откроется по адресу https://rtttr7735-rgb.github.io/stormcoast-drive/audi-80/

Посмотреть у себя: `python3 -m http.server` в этой папке, затем http://localhost:8000

- `audi-80.glb` — сама машина, 367 тысяч треугольников. Открывается в Blender и других 3D-программах.
- `index.html`, `style.css`, `app.js` — страница, камера и кнопки; `look.js` — студия, краска, стекло, фары.
- Кнопка «Поехали»: `street.js` — улица (1,5 км, больше 97 тысяч отдельных деталей), `traffic.js` — другие машины и их водители, `drive.js` — небо, солнце, езда, камеры и очки, `mold.js` — из чего всё это слеплено.
- `source/` — код, из которого собирается машина.

## Собрать машину заново

Нужен Python 3.11 или новее.

    pip install -r source/requirements.txt
    python3 source/build.py

Проверить страницу (нужен Playwright с Chromium): `node source/test.js`

Библиотека three.js собрана так:

    npm install three@0.186.1 esbuild@0.28.2
    npx esbuild source/three-entry.js --bundle --minify --format=esm --legal-comments=inline --outfile=three.bundle.min.js

Кузов подогнан под опубликованные размеры и фотографии настоящих машин, салон — по описанию из руководства для владельца, без фотографий.
Модель любительская, к компании Audi отношения не имеет. Чужие части и лицензии: `LICENSES.txt`.
