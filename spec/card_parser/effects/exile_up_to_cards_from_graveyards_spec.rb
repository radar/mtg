# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Exile up to X target cards from graveyards." do
  include_context "two player game"

  let(:text) do
    "Parsed Xgrave {X}{C}{C}\nKindred Instant — Eldrazi\nChoose two —\n" \
      "• Exile up to X target cards from graveyards.\n" \
      "• Exile target creature.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedXgrave)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let(:card) { Card("Parsed Xgrave", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }
  let(:dead) { Array.new(3) { Card("Grizzly Bears", owner: p2) } }

  def cast(x:, targets:)
    dead.each { p2.graveyard.add(_1) }
    p1.hand.add(card)
    p1.add_mana(colorless: x + 2)
    p1.cast(card:, value_for_x: x) do |action|
      action.choose_mode(Magic::Cards::ParsedXgrave::Mode1) { _1.targeting(*targets) }
      action.choose_mode(Magic::Cards::ParsedXgrave::Mode2) { _1.targeting(bears) }
      action.pay_mana(x: { colorless: x }, colorless: 2)
    end
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exiles up to X cards from graveyards" do
    cast(x: 2, targets: dead.first(2))

    expect(p2.graveyard.cards).to eq([dead.last])
    expect(game.exile.cards).to include(*dead.first(2))
  end

  it "rejects more than X targets" do
    expect { cast(x: 2, targets: dead) }.to raise_error(Magic::Actions::Cast::InvalidTarget)
  end
end
