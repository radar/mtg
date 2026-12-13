# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Kicker {G} and/or {1}{U}" do
  include_context "two player game"

  let(:text) do
    "Parsed Twin Kicker {1}{R}\nCreature — Eldrazi Wizard\n" \
      "Kicker {G} and/or {1}{U}\n" \
      "When you cast ~, if it was kicked with its {G} kicker, exile target artifact or enchantment an opponent controls.\n" \
      "When you cast ~, if it was kicked with its {1}{U} kicker, return target creature an opponent controls to its owner's hand.\n" \
      "2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedTwinKicker)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let(:creature) { Card("Parsed Twin Kicker", owner: p1) }
  let!(:opp_bears) { ResolvePermanent("Grizzly Bears", owner: p2) }
  let!(:opp_bears2) { ResolvePermanent("Grizzly Bears", owner: p2) }
  let!(:opp_sol_ring) { ResolvePermanent("Sol Ring", owner: p2) }
  let!(:opp_sol_ring2) { ResolvePermanent("Sol Ring", owner: p2) }

  def cast_it(green: false, blue: false)
    p1.hand.add(creature)
    p1.add_mana(colorless: 2, red: 2, green: 1, blue: 1)
    action = cast_action(card: creature, player: p1)
    action.pay_mana(generic: { red: 1 }, red: 1)
    action.pay_kicker(green: 1) if green
    # The main cost spends both {R}; the {1} of the {1}{U} kicker comes from a {C}.
    action.pay_kicker(generic: { colorless: 1 }, blue: 1) if blue
    game.take_action(action)
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "does nothing extra when not kicked" do
    cast_it

    expect(game.choices).to be_empty
  end

  it "exiles an artifact when the {G} kicker is paid" do
    cast_it(green: true)
    game.resolve_choice!(target: opp_sol_ring)

    expect(game.exile.cards.map(&:name)).to eq(["Sol Ring"])
    expect(p2.creatures.count).to eq(2)
  end

  it "bounces a creature when the {1}{U} kicker is paid" do
    cast_it(blue: true)
    game.resolve_choice!(target: opp_bears)

    expect(p2.hand.cards.map(&:name)).to include("Grizzly Bears")
    expect(game.exile.cards).to be_empty
  end
end
