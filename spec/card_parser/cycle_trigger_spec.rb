# frozen_string_literal: true

require "spec_helper"

RSpec.describe "cycle triggers" do
  include_context "two player game"

  def source_for(line)
    Magic::CardGenerator.generate(Magic::CardParser.parse("Test Drifter {2}{G}\nCreature — Beast\n#{line}\n2/2\n"))
  end

  it "fires Events::CardCycled when a card is cycled" do
    tusker = Card("Warped Tusker", owner: p1)
    p1.hand.add(tusker)
    p1.add_mana(green: 3)
    p1.cycle(card: tusker) { |a| a.pay_mana(generic: { green: 2 }, green: 1) }

    event = game.current_turn.events.find { _1.is_a?(Magic::Events::CardCycled) }
    expect([event.player, event.card]).to eq([p1, tusker])
  end

  it "writes a graveyard trigger for 'When you cycle ~'" do
    source = source_for("When you cycle ~, draw a card.")
    expect(source).to include("Events::CardCycled", "def self.works_from_graveyard? = true", "event.card == actor")
  end

  it "splits 'When you cast or cycle ~' into a cast and a cycle trigger" do
    source = source_for("When you cast or cycle ~, draw a card.")
    expect(source).to include("CastTrigger", "CycledTrigger")
  end
end
