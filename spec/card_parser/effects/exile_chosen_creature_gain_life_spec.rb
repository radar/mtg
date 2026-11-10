# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Choose target creature with mana value 3 or less. If ~ was kicked, instead choose target creature. Exile the chosen creature, then its controller gains life equal to its mana value." do
  include_context "two player game"

  let(:text) do
    "Parsed Expeller {1}{W}\nSorcery\nKicker {2}{W}\n" \
      "Choose target creature with mana value 3 or less. If this spell was kicked, instead choose target creature. " \
      "Exile the chosen creature, then its controller gains life equal to its mana value.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedExpeller)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }
  let!(:dragon) { ResolvePermanent("Shivan Dragon", owner: p2) }
  let(:card) { Card("Parsed Expeller", owner: p1).tap { p1.hand.add(_1) } }

  def cast(target, kicked: false)
    p1.add_mana(white: kicked ? 5 : 2)
    p1.cast(card:) do |action|
      action.pay_mana(white: 1, generic: { white: 1 })
      action.pay_kicker(white: 1, generic: { white: 2 }) if kicked
      action.targeting(target)
    end
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exiles a small creature and gives its controller life equal to its mana value" do
    expect { cast(bears) }.to change { p2.life }.by(2)
    expect(game.exile.cards.map(&:name)).to include("Grizzly Bears")
  end

  it "cannot target a bigger creature when not kicked" do
    expect { cast(dragon) }.to raise_error(StandardError)
  end

  it "targets any creature when kicked" do
    expect { cast(dragon, kicked: true) }.to change { p2.life }.by(6)
    expect(game.exile.cards.map(&:name)).to include("Shivan Dragon")
  end
end
