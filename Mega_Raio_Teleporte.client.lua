--[[
    MEGA RAIO + TELEPORTE (100% CLIENT-SIDE)

    Instalação:
    1. Crie um LocalScript em StarterPlayer > StarterPlayerScripts.
    2. Cole este código inteiro no LocalScript.

    Observação importante:
    Como não há RemoteEvents, a alteração do Terrain, as pedras e os efeitos
    existem apenas para o jogador local. Outros jogadores e o servidor não
    verão o buraco. Em experiências com StreamingEnabled, o servidor também
    pode restaurar visualmente partes do terreno quando a região for recarregada.
]]

--// Serviços
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

--// Referências
local jogador = Players.LocalPlayer
local playerGui = jogador:WaitForChild("PlayerGui")
local terrain = workspace.Terrain
local camera = workspace.CurrentCamera

--// Configurações
local COOLDOWN = 1.5
local DISTANCIA_MAXIMA = 3000
local ALTURA_RAIO = 420
local RAIO_BURACO = 15
local QUANTIDADE_PEDRAS = 28
local TEMPO_DAS_PEDRAS = 7
local RAIO_BUSCA_TELEPORTE = RAIO_BURACO + 7

--// Estado
local teleporteAtivo = false
local ultimoDisparo = -math.huge
local random = Random.new()

-- Pasta local para organizar os efeitos
local pastaEfeitos = Instance.new("Folder")
pastaEfeitos.Name = "MegaRaio_EfeitosLocais"
pastaEfeitos.Parent = workspace

--// Utilidades
local function obterPersonagem()
    local personagem = jogador.Character or jogador.CharacterAdded:Wait()
    local humanoid = personagem:FindFirstChildOfClass("Humanoid")
    local raiz = personagem:FindFirstChild("HumanoidRootPart")
    return personagem, humanoid, raiz
end

local function criarParteInvisivel(nome, posicao)
    local parte = Instance.new("Part")
    parte.Name = nome
    parte.Size = Vector3.new(0.2, 0.2, 0.2)
    parte.Transparency = 1
    parte.Anchored = true
    parte.CanCollide = false
    parte.CanQuery = false
    parte.CanTouch = false
    parte.CFrame = CFrame.new(posicao)
    parte.Parent = pastaEfeitos
    return parte
end

local function criarParametrosRaycast()
    local parametros = RaycastParams.new()
    parametros.FilterType = Enum.RaycastFilterType.Exclude

    local ignorar = {pastaEfeitos}
    if jogador.Character then
        table.insert(ignorar, jogador.Character)
    end

    parametros.FilterDescendantsInstances = ignorar
    parametros.IgnoreWater = false
    return parametros
end

-- Converte a posição 2D do mouse em um ponto 3D real do mapa.
local function obterPontoDoClique()
    camera = workspace.CurrentCamera
    if not camera then
        return nil
    end

    local mousePos = UserInputService:GetMouseLocation()
    local raioCamera = camera:ViewportPointToRay(mousePos.X, mousePos.Y)
    local resultado = workspace:Raycast(
        raioCamera.Origin,
        raioCamera.Direction * DISTANCIA_MAXIMA,
        criarParametrosRaycast()
    )

    if resultado then
        return resultado.Position
    end

    return nil
end

--// Botão de teleporte
local function criarBotaoTeleporte()
    local gui = Instance.new("ScreenGui")
    gui.Name = "MegaRaio_GUI"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = false
    gui.DisplayOrder = 20
    gui.Parent = playerGui

    local botao = Instance.new("TextButton")
    botao.Name = "BotaoTeleporte"
    botao.AnchorPoint = Vector2.new(1, 1)
    botao.Position = UDim2.new(1, -24, 1, -28)
    botao.Size = UDim2.fromOffset(190, 58)
    botao.BackgroundColor3 = Color3.fromRGB(35, 39, 55)
    botao.BackgroundTransparency = 0.12
    botao.BorderSizePixel = 0
    botao.AutoButtonColor = false
    botao.Font = Enum.Font.GothamBlack
    botao.Text = "TELEPORT: OFF"
    botao.TextColor3 = Color3.fromRGB(205, 210, 225)
    botao.TextSize = 18
    botao.Parent = gui

    local canto = Instance.new("UICorner")
    canto.CornerRadius = UDim.new(0, 15)
    canto.Parent = botao

    local borda = Instance.new("UIStroke")
    borda.Name = "Borda"
    borda.Color = Color3.fromRGB(105, 115, 150)
    borda.Thickness = 2
    borda.Transparency = 0.25
    borda.Parent = botao

    local gradiente = Instance.new("UIGradient")
    gradiente.Name = "Gradiente"
    gradiente.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(53, 58, 82)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(25, 28, 42))
    })
    gradiente.Rotation = 20
    gradiente.Parent = botao

    local escala = Instance.new("UIScale")
    escala.Scale = 1
    escala.Parent = botao

    local function atualizarVisual()
        local corFundo
        local corBorda
        local corTexto

        if teleporteAtivo then
            botao.Text = "TELEPORT: ON"
            corFundo = Color3.fromRGB(85, 36, 155)
            corBorda = Color3.fromRGB(205, 145, 255)
            corTexto = Color3.fromRGB(255, 255, 255)
            gradiente.Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.fromRGB(80, 190, 255)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(125, 35, 220))
            })
        else
            botao.Text = "TELEPORT: OFF"
            corFundo = Color3.fromRGB(35, 39, 55)
            corBorda = Color3.fromRGB(105, 115, 150)
            corTexto = Color3.fromRGB(205, 210, 225)
            gradiente.Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.fromRGB(53, 58, 82)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(25, 28, 42))
            })
        end

        TweenService:Create(botao, TweenInfo.new(0.18), {
            BackgroundColor3 = corFundo,
            BackgroundTransparency = teleporteAtivo and 0 or 0.12,
            TextColor3 = corTexto
        }):Play()

        TweenService:Create(borda, TweenInfo.new(0.18), {
            Color = corBorda,
            Transparency = teleporteAtivo and 0 or 0.25
        }):Play()
    end

    botao.MouseEnter:Connect(function()
        TweenService:Create(escala, TweenInfo.new(0.12), {Scale = 1.045}):Play()
    end)

    botao.MouseLeave:Connect(function()
        TweenService:Create(escala, TweenInfo.new(0.12), {Scale = 1}):Play()
    end)

    botao.Activated:Connect(function()
        teleporteAtivo = not teleporteAtivo
        atualizarVisual()

        escala.Scale = 0.94
        TweenService:Create(
            escala,
            TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
            {Scale = 1.045}
        ):Play()
    end)

    atualizarVisual()
    return gui, botao
end

--// Escavação real do Terrain local
local function criarBuraco(posicao)
    -- O centro fica um pouco abaixo da superfície para formar uma cratera,
    -- em vez de apagar uma esfera inteira acima do chão.
    local centroDaEscavacao = posicao - Vector3.new(0, RAIO_BURACO * 0.48, 0)

    local sucesso, erro = pcall(function()
        terrain:FillBall(centroDaEscavacao, RAIO_BURACO, Enum.Material.Air)
    end)

    if not sucesso then
        warn("Não foi possível cavar o Terrain local: " .. tostring(erro))
    end
end

--// Detritos físicos
local function criarPedras(posicao)
    for indice = 1, QUANTIDADE_PEDRAS do
        local angulo = random:NextNumber(0, math.pi * 2)
        local distancia = random:NextNumber(1.5, RAIO_BURACO * 0.72)
        local direcaoHorizontal = Vector3.new(math.cos(angulo), 0, math.sin(angulo))

        local pedra = Instance.new("Part")
        pedra.Name = "DetritoRaio_" .. indice
        pedra.Shape = Enum.PartType.Block
        pedra.Size = Vector3.new(
            random:NextNumber(0.7, 3.4),
            random:NextNumber(0.6, 2.7),
            random:NextNumber(0.8, 3.8)
        )
        pedra.CFrame = CFrame.new(
            posicao + direcaoHorizontal * distancia + Vector3.new(0, random:NextNumber(1, 4), 0)
        ) * CFrame.Angles(
            random:NextNumber(0, math.pi),
            random:NextNumber(0, math.pi),
            random:NextNumber(0, math.pi)
        )
        pedra.Material = (indice % 4 == 0) and Enum.Material.Slate or Enum.Material.Rock

        local tom = random:NextInteger(48, 82)
        pedra.Color = Color3.fromRGB(tom, tom - random:NextInteger(0, 10), tom + random:NextInteger(0, 8))
        pedra.Anchored = false
        pedra.CanCollide = true
        pedra.CanTouch = true
        pedra.CanQuery = false
        pedra.CastShadow = true
        pedra.Parent = pastaEfeitos

        -- Impulso proporcional à massa: lançamento para cima e para os lados.
        local velocidadeDesejada =
            direcaoHorizontal * random:NextNumber(42, 95)
            + Vector3.new(0, random:NextNumber(75, 135), 0)

        pedra:ApplyImpulse(velocidadeDesejada * pedra.AssemblyMass)
        pedra:ApplyAngularImpulse(Vector3.new(
            random:NextNumber(-18, 18),
            random:NextNumber(-18, 18),
            random:NextNumber(-18, 18)
        ) * pedra.AssemblyMass)

        Debris:AddItem(pedra, TEMPO_DAS_PEDRAS + random:NextNumber(-1, 2))
    end
end

--// Flash, faíscas e onda de choque
local function criarImpactoVisual(posicao)
    local marcador = criarParteInvisivel("ImpactoRaio", posicao + Vector3.new(0, 0.7, 0))

    local luz = Instance.new("PointLight")
    luz.Color = Color3.fromRGB(200, 220, 255)
    luz.Brightness = 22
    luz.Range = 65
    luz.Shadows = true
    luz.Parent = marcador

    local faiscas = Instance.new("ParticleEmitter")
    faiscas.Name = "FaiscasEletricas"
    faiscas.Texture = "rbxasset://textures/particles/sparkles_main.dds"
    faiscas.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.45, Color3.fromRGB(95, 190, 255)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(165, 65, 255))
    })
    faiscas.LightEmission = 1
    faiscas.LightInfluence = 0
    faiscas.Lifetime = NumberRange.new(0.35, 1.15)
    faiscas.Speed = NumberRange.new(45, 115)
    faiscas.SpreadAngle = Vector2.new(180, 180)
    faiscas.Drag = 3
    faiscas.Acceleration = Vector3.new(0, -55, 0)
    faiscas.Rotation = NumberRange.new(0, 360)
    faiscas.RotSpeed = NumberRange.new(-260, 260)
    faiscas.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1.3),
        NumberSequenceKeypoint.new(0.2, 0.65),
        NumberSequenceKeypoint.new(1, 0)
    })
    faiscas.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0),
        NumberSequenceKeypoint.new(0.75, 0.15),
        NumberSequenceKeypoint.new(1, 1)
    })
    faiscas.Rate = 0
    faiscas.Parent = marcador
    faiscas:Emit(135)

    local plasma = Instance.new("ParticleEmitter")
    plasma.Name = "Plasma"
    plasma.Texture = "rbxasset://textures/particles/fire_main.dds"
    plasma.Color = ColorSequence.new(
        Color3.fromRGB(235, 245, 255),
        Color3.fromRGB(105, 45, 255)
    )
    plasma.LightEmission = 1
    plasma.Lifetime = NumberRange.new(0.18, 0.48)
    plasma.Speed = NumberRange.new(8, 28)
    plasma.SpreadAngle = Vector2.new(180, 180)
    plasma.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 5),
        NumberSequenceKeypoint.new(0.5, 10),
        NumberSequenceKeypoint.new(1, 0)
    })
    plasma.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.08),
        NumberSequenceKeypoint.new(1, 1)
    })
    plasma.Rate = 0
    plasma.Parent = marcador
    plasma:Emit(35)

    -- Onda de choque luminosa expandindo rente ao chão.
    local onda = Instance.new("Part")
    onda.Name = "OndaDeChoque"
    onda.Shape = Enum.PartType.Ball
    onda.Size = Vector3.new(2, 0.35, 2)
    onda.Material = Enum.Material.Neon
    onda.Color = Color3.fromRGB(140, 95, 255)
    onda.Transparency = 0.18
    onda.Anchored = true
    onda.CanCollide = false
    onda.CanQuery = false
    onda.CanTouch = false
    onda.CFrame = CFrame.new(posicao + Vector3.new(0, 0.35, 0))
    onda.Parent = pastaEfeitos

    TweenService:Create(
        onda,
        TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        {Size = Vector3.new(RAIO_BURACO * 3.2, 0.12, RAIO_BURACO * 3.2), Transparency = 1}
    ):Play()

    TweenService:Create(luz, TweenInfo.new(0.32), {Brightness = 0, Range = 8}):Play()

    Debris:AddItem(onda, 0.5)
    Debris:AddItem(marcador, 2.2)
end

--// Mega raio
local function dispararRaio(posicao)
    local topo = posicao + Vector3.new(0, ALTURA_RAIO, 0)
    local comprimento = ALTURA_RAIO
    local meio = posicao + Vector3.new(0, comprimento / 2, 0)

    local suporteTopo = criarParteInvisivel("TopoRaio", topo)
    local suporteImpacto = criarParteInvisivel("BaseRaio", posicao)

    local anexoTopo = Instance.new("Attachment")
    anexoTopo.Parent = suporteTopo

    local anexoBase = Instance.new("Attachment")
    anexoBase.Parent = suporteImpacto

    -- Beam principal, com curvas para dar um aspecto elétrico.
    local beam = Instance.new("Beam")
    beam.Name = "MegaBeam"
    beam.Attachment0 = anexoTopo
    beam.Attachment1 = anexoBase
    beam.FaceCamera = true
    beam.Width0 = 11
    beam.Width1 = 7
    beam.Segments = 18
    beam.CurveSize0 = random:NextNumber(-15, 15)
    beam.CurveSize1 = random:NextNumber(-15, 15)
    beam.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.35, Color3.fromRGB(120, 210, 255)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(155, 55, 255))
    })
    beam.Transparency = NumberSequence.new(0)
    beam.LightEmission = 1
    beam.LightInfluence = 0
    beam.Brightness = 8
    beam.Parent = suporteImpacto

    -- Núcleo sólido dá peso visual ao raio e desce rapidamente do céu.
    local nucleo = Instance.new("Part")
    nucleo.Name = "NucleoDoRaio"
    nucleo.Size = Vector3.new(5.5, 2, 5.5)
    nucleo.Material = Enum.Material.Neon
    nucleo.Color = Color3.fromRGB(225, 240, 255)
    nucleo.Transparency = 0.03
    nucleo.Anchored = true
    nucleo.CanCollide = false
    nucleo.CanQuery = false
    nucleo.CanTouch = false
    nucleo.CFrame = CFrame.new(topo)
    nucleo.Parent = pastaEfeitos

    local descida = TweenService:Create(
        nucleo,
        TweenInfo.new(0.11, Enum.EasingStyle.Quart, Enum.EasingDirection.In),
        {
            Size = Vector3.new(5.5, comprimento, 5.5),
            CFrame = CFrame.new(meio)
        }
    )
    descida:Play()

    task.wait(0.1)

    criarImpactoVisual(posicao)
    criarBuraco(posicao)
    criarPedras(posicao)

    -- O clarão desaparece rapidamente sem deixar instâncias acumuladas.
    TweenService:Create(
        nucleo,
        TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        {Transparency = 1, Size = Vector3.new(0.5, comprimento, 0.5)}
    ):Play()

    task.spawn(function()
        for passo = 1, 7 do
            local alpha = passo / 7
            beam.Width0 = 11 * (1 - alpha)
            beam.Width1 = 7 * (1 - alpha)
            beam.Transparency = NumberSequence.new(math.clamp(alpha, 0, 1))
            task.wait(0.035)
        end
        beam.Enabled = false
    end)

    Debris:AddItem(nucleo, 0.4)
    Debris:AddItem(suporteTopo, 0.5)
    Debris:AddItem(suporteImpacto, 0.5)
end

--// Procura chão sólido próximo à borda da cratera.
local function encontrarPontoSeguro(posicao, raiz)
    local parametros = criarParametrosRaycast()
    local melhorPonto = nil
    local melhorDistancia = math.huge
    local origemAtual = raiz.Position

    -- Testa vários pontos ao redor da cratera recém-aberta.
    for indice = 1, 16 do
        local angulo = ((indice - 1) / 16) * math.pi * 2
        local deslocamento = Vector3.new(math.cos(angulo), 0, math.sin(angulo)) * RAIO_BUSCA_TELEPORTE
        local candidato = posicao + deslocamento
        local origemRaio = candidato + Vector3.new(0, 90, 0)
        local resultado = workspace:Raycast(origemRaio, Vector3.new(0, -220, 0), parametros)

        if resultado and resultado.Normal.Y > 0.35 then
            local distanciaHorizontal = (
                Vector3.new(resultado.Position.X, 0, resultado.Position.Z)
                - Vector3.new(origemAtual.X, 0, origemAtual.Z)
            ).Magnitude

            if distanciaHorizontal < melhorDistancia then
                melhorDistancia = distanciaHorizontal
                melhorPonto = resultado.Position
            end
        end
    end

    -- Fallback: fica acima do impacto caso nenhuma borda segura seja encontrada.
    return melhorPonto or (posicao + Vector3.new(0, RAIO_BURACO + 5, 0))
end

--// Teleporte seguro
local function teleportarJogador(posicao)
    local personagem, humanoid, raiz = obterPersonagem()
    if not personagem or not humanoid or not raiz or humanoid.Health <= 0 then
        return
    end

    local pontoSeguro = encontrarPontoSeguro(posicao, raiz)
    local alturaDosPes = humanoid.HipHeight + (raiz.Size.Y * 0.5) + 0.65
    local destino = pontoSeguro + Vector3.new(0, alturaDosPes, 0)

    -- Mantém a direção horizontal para a qual o jogador já estava olhando.
    local frente = raiz.CFrame.LookVector
    frente = Vector3.new(frente.X, 0, frente.Z)
    if frente.Magnitude < 0.01 then
        frente = Vector3.new(0, 0, -1)
    else
        frente = frente.Unit
    end

    -- Zera velocidades para evitar que o personagem atravesse o chão ao chegar.
    raiz.AssemblyLinearVelocity = Vector3.zero
    raiz.AssemblyAngularVelocity = Vector3.zero
    raiz.CFrame = CFrame.lookAt(destino, destino + frente)
end

--// Inicialização da interface
criarBotaoTeleporte()

-- Atualiza a câmera após respawn, caso necessário.
jogador.CharacterAdded:Connect(function()
    task.wait(0.2)
    camera = workspace.CurrentCamera
end)

--// Entrada principal: clique esquerdo
UserInputService.InputBegan:Connect(function(input, processadoPelaInterface)
    -- Impede que clicar no botão também dispare um raio.
    if processadoPelaInterface then
        return
    end

    if input.UserInputType ~= Enum.UserInputType.MouseButton1 then
        return
    end

    local agora = os.clock()
    if agora - ultimoDisparo < COOLDOWN then
        return
    end

    local posicao = obterPontoDoClique()
    if not posicao then
        return
    end

    ultimoDisparo = agora

    task.spawn(function()
        dispararRaio(posicao)
    end)

    if teleporteAtivo then
        task.spawn(function()
            -- Pequeno atraso para a cratera existir antes de procurar sua borda.
            task.wait(0.15)
            teleportarJogador(posicao)
        end)
    end
end)
