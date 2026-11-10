# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Exile target creature with mana value X or less." do
  include_context "two player game"

  let(:text) do
    "Parsed Xexile {X}{C}{C}\nKindred Instant — Eldrazi\nChoose two —\n" \
      "• Exile target creature with mana value X or less.\n" \
      "• Target player creates X 0/1 colorless Eldrazi Spawn creature tokens with \"Sacrifice this token: Add {C}.\"\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedXexile)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let(:card) { Card("Parsed Xexile", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }
  let!(:dreadmaw) { ResolvePermanent("Serra Angel", owner: p2) }

  def cast(x:, target:)
    p1.hand.add(card)
    p1.add_mana(colorless: x + 2)
    p1.cast(card:, value_for_x: x) do |action|
      action.choose_mode(Magic::Cards::ParsedXexile::Mode1) { _1.targeting(target) }
      action.choose_mode(Magic::Cards::ParsedXexile::Mode2) { _1.targeting(p1) }
      action.pay_mana(x: { colorless: x }, colorless: 2)
    end
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exiles a creature whose mana value is X or less" do
    cast(x: 2, target: bears)

    expect(game.exile.cards.map(&:name)).to include("Grizzly Bears")
  end

  it "cannot target a creature with a higher mana value" do
    expect { cast(x: 2, target: dreadmaw) }.to raise_error(StandardError)
  end
end
