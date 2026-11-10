# frozen_string_literal: true

require "spec_helper"

RSpec.describe "A modal spell whose bullets use X (Kozilek's Command)" do
  include_context "two player game"

  let(:text) do
    "Parsed Xcommand {X}{C}{C}\nKindred Instant — Eldrazi\nChoose two —\n" \
      "• Target player creates X 0/1 colorless Eldrazi Spawn creature tokens with \"Sacrifice this token: Add {C}.\"\n" \
      "• Exile target creature.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedXcommand)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let(:card) { Card("Parsed Xcommand", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }

  def spawns(player) = player.creatures.select { _1.name == "Eldrazi Spawn" }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "creates X Eldrazi Spawn for the target player" do
    p1.hand.add(card)
    p1.add_mana(colorless: 5)
    p1.cast(card:, value_for_x: 3) do |action|
      action.choose_mode(Magic::Cards::ParsedXcommand::Mode1) { _1.targeting(p2) }
      action.choose_mode(Magic::Cards::ParsedXcommand::Mode2) { _1.targeting(bears) }
      action.pay_mana(x: { colorless: 3 }, colorless: 2)
    end
    game.stack.resolve!
    game.settle!

    expect(spawns(p2).count).to eq(3)
    expect(p2.creatures.map(&:name)).not_to include("Grizzly Bears")
  end
end
