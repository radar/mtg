# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

# More {X} activated abilities (see also spec/card_parser/activated_ability_x_cost_spec.rb): X read only by a lambda,
# {X}{X}, a target, and the lines left unparsed because X would be needed outside `resolve!`.
RSpec.describe "Activated abilities with {X} in the cost" do
  include CardParserHelpers
  include_context "two player game"

  # {T} and "Sacrifice ~" are paid automatically.
  def activate(permanent, x:, payment:, target: nil)
    p1.activate_ability(ability: permanent.activated_abilities.first, value_for_x: x) do |a|
      a.targeting(target) if target
      a.pay_mana(payment) if payment.any?
    end
    game.stack.resolve!
    game.settle!
  end

  it "gains X life (Oracle of Nectars)" do
    load_card("Parsed Nectar Oracle {2}{G}{W}\nCreature — Elf Cleric\n{X}, {T}: You gain X life.\n2/2\n")
    oracle = ResolvePermanent("Parsed Nectar Oracle", owner: p1)
    p1.add_mana(green: 3)
    activate(oracle, x: 3, payment: { x: { green: 3 } })

    expect(p1.life).to eq(23)
    expect(oracle).to be_tapped
  end

  it "costs twice X for {X}{X} and mills the target X cards (Whetwheel)" do
    load_card("Parsed Whet Wheel {4}\nArtifact\n{X}{X}, {T}: Target player mills X cards.\n")
    wheel = ResolvePermanent("Parsed Whet Wheel", owner: p1)
    p1.add_mana(blue: 4)
    activate(wheel, x: 2, payment: { x: { blue: 4 } }, target: p2)

    expect(p1.mana_pool.values.sum).to eq(0)
    expect(p2.graveyard.cards.size).to eq(2)
  end

  it "deals X damage and sacrifices itself (Cinder Elemental)" do
    load_card("Parsed Cinder Spirit {3}{R}\nCreature — Elemental\n{X}{R}, {T}, Sacrifice ~: It deals X damage to any target.\n2/2\n")
    elemental = ResolvePermanent("Parsed Cinder Spirit", owner: p1)
    p1.add_mana(red: 4)
    activate(elemental, x: 3, payment: { red: 1, x: { red: 3 } }, target: p2)

    expect(p2.life).to eq(17)
    expect(p1.graveyard.cards.map(&:name)).to include("Parsed Cinder Spirit")
  end

  context "X read only inside a search filter (Citanul Flute)" do
    let(:text) { "Parsed Citanul Pipe {5}\nArtifact\n{X}, {T}: Search your library for a creature card with mana value X or less, reveal it, put it into your hand, then shuffle.\n" }

    it "takes value_for_x in resolve! and offers only creatures with mana value X or less" do
      load_card(text)
      flute = ResolvePermanent("Parsed Citanul Pipe", owner: p1)
      bears = Card("Grizzly Bears", owner: p1)
      dreadmaw = Card("Colossal Dreadmaw", owner: p1)
      p1.library.add(bears)
      p1.library.add(dreadmaw)
      p1.add_mana(green: 2)
      activate(flute, x: 2, payment: { x: { green: 2 } })

      choice = game.choices.last
      expect(choice).to be_a(Magic::Choice::SearchLibrary)
      expect(choice.choices).to include(bears)
      expect(choice.choices).not_to include(dreadmaw)
    end
  end

  it "leaves X it can't read at resolution unparsed" do
    rule = Magic::CardParser::Rules::ActivatedAbility
    # A target filter is checked before X reaches the ability (Minamo Sightbender).
    expect { rule.parse("{X}, {T}: Target creature with power X or less can't be blocked this turn.") }
      .to raise_error(Magic::CardParser::UnsupportedCard)
    # "Exile X cards" isn't a cost Costs::Parser knows (Necropolis Fiend).
    expect(rule.parse("{X}, {T}, Exile X cards from your graveyard: Target creature gets -X/-X until end of turn.")).to be_nil
  end
end
