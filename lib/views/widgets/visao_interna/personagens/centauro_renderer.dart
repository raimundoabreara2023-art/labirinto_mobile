import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../../../services/sprite_service.dart';

/// Desenha o minotauro (PNG sem fundo) em pé no chão do labirinto.
///
/// O raycasting entrega [centro] e [tamanho] já calculados pela perspectiva:
/// a base do tamanho (centro.dy + tamanho / 2) é exatamente a linha do chão
/// onde o minotauro pisa. Aqui ancoramos os cascos nessa linha, projetamos
/// uma sombra dinâmica, aplicamos respiração/peso corporal conforme o estado
/// e a luz da tocha conforme a distância.
class CentauroRenderer {
  /// Altura do minotauro em relação ao [tamanho] recebido.
  /// O sprite chega com 70% da altura da parede; 1.25 deixa o minotauro
  /// com cerca de 87% da altura do corredor.
  static const double _fatorAltura = 1.25;

  /// Fator reduzido apenas para a pose final de Game Over, compensando
  /// a proporção mais larga e o enquadramento próximo da imagem final.
  static const double _fatorAlturaGameOver = 0.68;

  void desenhar(
    Canvas canvas, {
    required Offset centro,
    required double tamanho,
    required IconData icone,
    required Color cor,
    required Color corBrilho,
    required ui.Image? imagem,
    required double distancia,
    EstadoMinotauro estado = EstadoMinotauro.parado,
    bool andando = false,
    double fase = 0,
  }) {
    if (imagem == null) return;

    final proporcao = imagem.width / imagem.height;
    final fatorAlturaAtual =
        estado == EstadoMinotauro.gameOver ? _fatorAlturaGameOver : _fatorAltura;
    final altura = tamanho * fatorAlturaAtual;
    final largura = altura * proporcao;

    // Ponto onde os cascos tocam o chão.
    final pesX = centro.dx;
    final pesY = centro.dy + tamanho / 2;

    // Luz da tocha: mais longe, mais escuro (mesma curva usada nos sprites).
    final luz = cor.a.clamp(0.4, 1.0).toDouble();

    // Dinâmica corporal por estado para dar peso e organicidade ao movimento:
    double pulo = 0.0;
    double balanco = 0.0;
    double escalaX = 1.0;
    double escalaY = 1.0;
    double fatorSombra = 1.0;

    switch (estado) {
      case EstadoMinotauro.corrida:
        // Passada pesada e assimétrica: sobe rápido na impulsão e assenta no chão.
        final ondaPasso = sin(fase * 2 * pi);
        final impacto = pow(ondaPasso.abs(), 0.75).toDouble();
        pulo = impacto * altura * 0.022;
        balanco = ondaPasso * 0.036;
        escalaX = 1.0 + (1.0 - impacto) * 0.018;
        escalaY = 1.0 - (1.0 - impacto) * 0.014;
        fatorSombra = 1.0 - impacto * 0.14;
        break;

      case EstadoMinotauro.andando:
        // Caminhada firme com transferência lateral de peso entre os cascos.
        final ondaPasso = sin(fase * 2 * pi);
        final impacto = ondaPasso.abs();
        pulo = impacto * altura * 0.012;
        balanco = ondaPasso * 0.022;
        escalaX = 1.0 + (1.0 - impacto) * 0.010;
        escalaY = 1.0 - (1.0 - impacto) * 0.008;
        fatorSombra = 1.0 - impacto * 0.08;
        break;

      case EstadoMinotauro.rugido:
        // Estufa o peito e vibra levemente durante o rugido intimidador.
        final estufo = sin(fase * pi).clamp(0.0, 1.0).toDouble();
        final tremor = sin(fase * 10 * pi) * 0.008 * estufo;
        escalaX = 1.0 + estufo * 0.032;
        escalaY = 1.0 + estufo * 0.020;
        balanco = tremor;
        fatorSombra = 1.0 + estufo * 0.06;
        break;

      case EstadoMinotauro.ataque:
        // Inclinação de avanço no golpe de machado com compressão no impacto.
        final golpe = sin(fase * 2 * pi);
        pulo = max(0.0, -golpe) * altura * 0.010;
        balanco = golpe * 0.030;
        escalaX = 1.0 + max(0.0, golpe) * 0.022;
        escalaY = 1.0 - max(0.0, golpe) * 0.016;
        fatorSombra = 1.0 + max(0.0, golpe) * 0.10;
        break;

      case EstadoMinotauro.gameOver:
        // Pose final firme após o golpe único: respiração lenta sem repetir golpe.
        final resp = 0.5 - 0.5 * cos(fase * 2 * pi);
        escalaX = 1.0 + resp * 0.012;
        escalaY = 1.0 + resp * 0.008;
        fatorSombra = 1.0 + resp * 0.03;
        break;

      case EstadoMinotauro.parado:
        // Respiração profunda e pesada mesmo quando parado ou no fim de passo.
        final resp = 0.5 - 0.5 * cos(fase * 2 * pi);
        escalaX = 1.0 + resp * 0.016;
        escalaY = 1.0 + resp * 0.012;
        balanco = sin(fase * 2 * pi) * 0.006;
        fatorSombra = 1.0 + resp * 0.04;
        break;
    }

    // Sombra de contato no chão, ancorada nos cascos e reagindo à altura/peso.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(pesX, pesY - altura * 0.01),
        width: largura * 0.76 * fatorSombra,
        height: altura * 0.072 * fatorSombra,
      ),
      Paint()
        ..color = Color.fromRGBO(0, 0, 0, 0.52 * luz)
        ..isAntiAlias = true,
    );

    canvas.save();
    canvas.translate(pesX, pesY - pulo);
    canvas.rotate(balanco);
    canvas.scale(escalaX, escalaY);

    final paint = Paint()
      ..isAntiAlias = true
      ..filterQuality = FilterQuality.high
      ..colorFilter = ColorFilter.mode(
        Color.fromRGBO(
          (255 * luz).round(),
          (240 * luz).round(),
          (230 * luz).round(),
          1.0,
        ),
        BlendMode.modulate,
      );

    canvas.drawImageRect(
      imagem,
      Rect.fromLTWH(0, 0, imagem.width.toDouble(), imagem.height.toDouble()),
      Rect.fromLTWH(-largura / 2, -altura, largura, altura),
      paint,
    );

    canvas.restore();
  }
}
