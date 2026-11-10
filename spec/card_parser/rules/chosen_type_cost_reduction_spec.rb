# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"As ~ enters, choose a creature type\" + \"Creature spells of the chosen type cost {2} less to cast\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Incubator {3}\nArtifact\nAs ~ enters, choose a creature type.\nCreature spells of the chosen type cost {2} less to cast.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedIncubator)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  def cost_of(card)
    Magic::Actions::Cast.new(card:, player: card.owner, game:).mana_cost.cost
  end

  def resolve_incubator(type)
    incubator = ResolvePermanent("Parsed Incubator", owner: p1)
    game.resolve_choice!(creature_type: type)
    game.tick!
    incubator
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "asks for a creature type and stores it" do
    incubator = ResolvePermanent("Parsed Incubator", owner: p1)
    expect(game.choices.first).to be_a(Magic::Choice::ChooseCreatureTypeForPermanent)
    game.resolve_choice!(creature_type: "Pegasus")
    expect(incubator.chosen_creature_type).to eq("Pegasus")
  end

  it "reduces any player's creature spell of the chosen type" do
    resolve_incubator("Pegasus")

    expect(cost_of(Card("Vryn Wingmare", owner: p1))).to eq({ generic: 0, white: 1 })
    expect(cost_of(Card("Vryn Wingmare", owner: p2))).to eq({ generic: 0, white: 1 })
  end

  it "leaves other creature types alone" do
    resolve_incubator("Elf")

    expect(cost_of(Card("Vryn Wingmare", owner: p1))).to eq({ generic: 2, white: 1 })
  end
end
