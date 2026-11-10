# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Target player can't cast spells this turn. If ~ was kicked, creatures can't attack this turn." do
  include_context "two player game"

  let(:text) do
    "Parsed Quiet Chant {W}\nInstant\nKicker {W}\nTarget player can't cast spells this turn. " \
      "If this spell was kicked, creatures can't attack this turn.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedQuietChant)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  def cast_chant(kicked:)
    card = Card("Parsed Quiet Chant", owner: p1)
    p1.hand.add(card)
    p1.add_mana(white: kicked ? 2 : 1)
    p1.cast(card:) do |a|
      a.pay_mana(white: 1)
      a.pay_kicker(white: 1) if kicked
      a.targeting(p2)
    end
    game.stack.resolve!
    game.settle!
  end

  def attack_with_bears
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    yield
    skip_to_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker: bears, target: p2)
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "stops the target player casting spells, but not attacks, when unkicked" do
    expect { attack_with_bears { cast_chant(kicked: false) } }.not_to raise_error
    expect(p2.spell_cast_limit_reached?).to be(true)
    expect(p1.spell_cast_limit_reached?).to be_falsey
  end

  it "also stops creatures attacking when kicked" do
    expect { attack_with_bears { cast_chant(kicked: true) } }.to raise_error(Magic::IllegalAction, /can't attack/)
  end
end
