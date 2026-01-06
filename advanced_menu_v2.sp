<!DOCTYPE html>
<html lang="ru">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Добро пожаловать на сервер!</title>
    <style>
        * {
            margin: 0;
            padding: 0;
            box-sizing: border-box;
        }

        body {
            font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            color: #fff;
            overflow-x: hidden;
        }

        /* Анимированный фон */
        .bg-animation {
            position: fixed;
            top: 0;
            left: 0;
            width: 100%;
            height: 100%;
            z-index: -1;
            overflow: hidden;
        }

        .bg-animation span {
            position: absolute;
            display: block;
            width: 20px;
            height: 20px;
            background: rgba(255, 255, 255, 0.1);
            animation: float 25s infinite;
            bottom: -150px;
        }

        .bg-animation span:nth-child(1) {
            left: 10%;
            width: 80px;
            height: 80px;
            animation-delay: 0s;
        }

        .bg-animation span:nth-child(2) {
            left: 20%;
            width: 20px;
            height: 20px;
            animation-delay: 2s;
            animation-duration: 12s;
        }

        .bg-animation span:nth-child(3) {
            left: 25%;
            width: 60px;
            height: 60px;
            animation-delay: 4s;
        }

        .bg-animation span:nth-child(4) {
            left: 40%;
            width: 40px;
            height: 40px;
            animation-delay: 0s;
            animation-duration: 18s;
        }

        .bg-animation span:nth-child(5) {
            left: 60%;
            width: 50px;
            height: 50px;
            animation-delay: 0s;
        }

        .bg-animation span:nth-child(6) {
            left: 80%;
            width: 70px;
            height: 70px;
            animation-delay: 3s;
        }

        .bg-animation span:nth-child(7) {
            left: 90%;
            width: 30px;
            height: 30px;
            animation-delay: 7s;
        }

        @keyframes float {
            0% {
                transform: translateY(0) rotate(0deg);
                opacity: 1;
                border-radius: 0;
            }
            100% {
                transform: translateY(-1000px) rotate(720deg);
                opacity: 0;
                border-radius: 50%;
            }
        }

        /* Контейнер */
        .container {
            max-width: 1200px;
            margin: 0 auto;
            padding: 20px;
        }

        /* Заголовок */
        .header {
            text-align: center;
            padding: 40px 20px;
            animation: fadeInDown 1s ease;
        }

        .header h1 {
            font-size: 3.5em;
            font-weight: bold;
            text-shadow: 3px 3px 6px rgba(0, 0, 0, 0.3);
            margin-bottom: 10px;
            background: linear-gradient(45deg, #fff, #ffd700);
            -webkit-background-clip: text;
            -webkit-text-fill-color: transparent;
            background-clip: text;
        }

        .header p {
            font-size: 1.3em;
            opacity: 0.9;
            text-shadow: 2px 2px 4px rgba(0, 0, 0, 0.3);
        }

        /* Карточки */
        .cards {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(300px, 1fr));
            gap: 25px;
            margin: 30px 0;
        }

        .card {
            background: rgba(255, 255, 255, 0.1);
            backdrop-filter: blur(10px);
            border-radius: 20px;
            padding: 30px;
            box-shadow: 0 8px 32px 0 rgba(31, 38, 135, 0.37);
            border: 1px solid rgba(255, 255, 255, 0.18);
            transition: transform 0.3s ease, box-shadow 0.3s ease;
            animation: fadeInUp 1s ease;
        }

        .card:hover {
            transform: translateY(-10px);
            box-shadow: 0 15px 40px 0 rgba(31, 38, 135, 0.5);
        }

        .card h2 {
            font-size: 1.8em;
            margin-bottom: 15px;
            color: #ffd700;
            text-shadow: 2px 2px 4px rgba(0, 0, 0, 0.3);
        }

        .card ul {
            list-style: none;
            padding-left: 0;
        }

        .card ul li {
            padding: 10px 0;
            border-bottom: 1px solid rgba(255, 255, 255, 0.1);
            font-size: 1.1em;
            display: flex;
            align-items: center;
        }

        .card ul li:last-child {
            border-bottom: none;
        }

        .card ul li:before {
            content: "✓";
            color: #4ade80;
            font-weight: bold;
            margin-right: 10px;
            font-size: 1.3em;
        }

        /* Информация о сервере */
        .server-info {
            background: rgba(255, 255, 255, 0.15);
            backdrop-filter: blur(10px);
            border-radius: 20px;
            padding: 30px;
            margin: 30px 0;
            box-shadow: 0 8px 32px 0 rgba(31, 38, 135, 0.37);
            border: 1px solid rgba(255, 255, 255, 0.18);
            animation: fadeIn 1.5s ease;
        }

        .server-info h2 {
            font-size: 2em;
            margin-bottom: 20px;
            color: #ffd700;
            text-align: center;
        }

        .info-grid {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(250px, 1fr));
            gap: 20px;
            margin-top: 20px;
        }

        .info-item {
            background: rgba(255, 255, 255, 0.1);
            padding: 20px;
            border-radius: 15px;
            text-align: center;
            transition: transform 0.3s ease;
        }

        .info-item:hover {
            transform: scale(1.05);
        }

        .info-item .label {
            font-size: 0.9em;
            opacity: 0.8;
            margin-bottom: 5px;
        }

        .info-item .value {
            font-size: 1.5em;
            font-weight: bold;
            color: #4ade80;
        }

        /* Кнопки */
        .buttons {
            display: flex;
            justify-content: center;
            gap: 20px;
            margin: 40px 0;
            flex-wrap: wrap;
        }

        .btn {
            padding: 15px 40px;
            border: none;
            border-radius: 50px;
            font-size: 1.1em;
            font-weight: bold;
            cursor: pointer;
            transition: all 0.3s ease;
            text-decoration: none;
            display: inline-block;
            box-shadow: 0 5px 15px rgba(0, 0, 0, 0.2);
        }

        .btn-primary {
            background: linear-gradient(45deg, #4ade80, #22c55e);
            color: white;
        }

        .btn-primary:hover {
            transform: translateY(-3px);
            box-shadow: 0 8px 20px rgba(74, 222, 128, 0.4);
        }

        .btn-secondary {
            background: linear-gradient(45deg, #f59e0b, #ea580c);
            color: white;
        }

        .btn-secondary:hover {
            transform: translateY(-3px);
            box-shadow: 0 8px 20px rgba(245, 158, 11, 0.4);
        }

        .btn-discord {
            background: linear-gradient(45deg, #5865f2, #4752c4);
            color: white;
        }

        .btn-discord:hover {
            transform: translateY(-3px);
            box-shadow: 0 8px 20px rgba(88, 101, 242, 0.4);
        }

        /* Футер */
        .footer {
            text-align: center;
            padding: 30px;
            margin-top: 40px;
            border-top: 1px solid rgba(255, 255, 255, 0.1);
            animation: fadeIn 2s ease;
        }

        .footer p {
            opacity: 0.7;
            font-size: 1em;
        }

        /* Анимации */
        @keyframes fadeInDown {
            from {
                opacity: 0;
                transform: translateY(-30px);
            }
            to {
                opacity: 1;
                transform: translateY(0);
            }
        }

        @keyframes fadeInUp {
            from {
                opacity: 0;
                transform: translateY(30px);
            }
            to {
                opacity: 1;
                transform: translateY(0);
            }
        }

        @keyframes fadeIn {
            from {
                opacity: 0;
            }
            to {
                opacity: 1;
            }
        }

        /* Прокручивающийся текст */
        .marquee {
            background: rgba(255, 215, 0, 0.2);
            padding: 15px;
            margin: 20px 0;
            border-radius: 10px;
            overflow: hidden;
            white-space: nowrap;
        }

        .marquee span {
            display: inline-block;
            animation: scroll 15s linear infinite;
            font-size: 1.2em;
            font-weight: bold;
            color: #ffd700;
        }

        @keyframes scroll {
            0% {
                transform: translateX(100%);
            }
            100% {
                transform: translateX(-100%);
            }
        }

        /* Адаптивность */
        @media (max-width: 768px) {
            .header h1 {
                font-size: 2.5em;
            }

            .header p {
                font-size: 1em;
            }

            .cards {
                grid-template-columns: 1fr;
            }

            .buttons {
                flex-direction: column;
                align-items: center;
            }

            .btn {
                width: 80%;
            }
        }
    </style>
</head>
<body>
    <!-- Анимированный фон -->
    <div class="bg-animation">
        <span></span>
        <span></span>
        <span></span>
        <span></span>
        <span></span>
        <span></span>
        <span></span>
    </div>

    <div class="container">
        <!-- Заголовок -->
        <div class="header">
            <h1>Добро пожаловать!</h1>
            <p>Counter-Strike: Source - Лучший игровой опыт</p>
        </div>

        <!-- Бегущая строка -->
        <div class="marquee">
            <span>🎮 Новый сезон начался! | 💎 Скидки в магазине 50% | 🏆 Турнир каждую субботу в 20:00 | 🎁 Бонусы за активность | ⭐ Присоединяйтесь к нашему Discord!</span>
        </div>

        <!-- Информация о сервере -->
        <div class="server-info">
            <h2>Информация о сервере</h2>
            <div class="info-grid">
                <div class="info-item">
                    <div class="label">Онлайн игроков</div>
                    <div class="value">24/32</div>
                </div>
                <div class="info-item">
                    <div class="label">Текущая карта</div>
                    <div class="value">de_dust2</div>
                </div>
                <div class="info-item">
                    <div class="label">Режим игры</div>
                    <div class="value">DeathMatch</div>
                </div>
                <div class="info-item">
                    <div class="label">Uptime</div>
                    <div class="value">99.9%</div>
                </div>
            </div>
        </div>

        <!-- Карточки с информацией -->
        <div class="cards">
            <!-- Правила сервера -->
            <div class="card">
                <h2>📋 Правила сервера</h2>
                <ul>
                    <li>Запрещено использование читов</li>
                    <li>Уважайте других игроков</li>
                    <li>Не спамьте в чате</li>
                    <li>Слушайте администрацию</li>
                    <li>Не оскорбляйте игроков</li>
                    <li>Играйте честно</li>
                </ul>
            </div>

            <!-- Возможности -->
            <div class="card">
                <h2>⚡ Возможности</h2>
                <ul>
                    <li>Система рангов и уровней</li>
                    <li>Магазин с перками</li>
                    <li>Уникальные скины оружия</li>
                    <li>VIP привилегии</li>
                    <li>Ежедневные награды</li>
                    <li>Турниры с призами</li>
                </ul>
            </div>

            <!-- Команды -->
            <div class="card">
                <h2>💬 Полезные команды</h2>
                <ul>
                    <li>!menu - Открыть главное меню</li>
                    <li>!shop - Открыть магазин</li>
                    <li>!stats - Ваша статистика</li>
                    <li>!rank - Ваш текущий ранг</li>
                    <li>!vip - VIP привилегии</li>
                    <li>!help - Помощь</li>
                </ul>
            </div>
        </div>

        <!-- Кнопки -->
        <div class="buttons">
            <a href="#" class="btn btn-primary">🎮 Начать играть</a>
            <a href="#" class="btn btn-secondary">💎 Купить VIP</a>
            <a href="https://discord.gg/example" class="btn btn-discord">💬 Discord</a>
        </div>

        <!-- Футер -->
        <div class="footer">
            <p>© 2026 Ваш сервер CS:S | Все права защищены</p>
            <p>Играйте с удовольствием и соблюдайте правила!</p>
        </div>
    </div>

    <script>
        // Интерактивность карточек
        document.querySelectorAll('.card').forEach(card => {
            card.addEventListener('click', function() {
                this.style.background = 'rgba(255, 255, 255, 0.2)';
                setTimeout(() => {
                    this.style.background = 'rgba(255, 255, 255, 0.1)';
                }, 200);
            });
        });
    </script>
</body>
</html>
