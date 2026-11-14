# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Rules::ActivatedAbility do
  it "parses costs, turning ~ into {this}" do
    rule = described_class.parse("{1}, {T}, Sacrifice ~: Draw a card.")
    expect(rule.costs).to eq("{1}, {T}, Sacrifice {this}")
    expect(rule.effect_list.effects).to eq([Magic::CardParser::Effects::DrawCards.new(1)])
    expect(rule.sorcery_speed).to eq(false)
  end

  it "parses coloured mana, sacrificing a creature, and a sorcery-speed restriction" do
    rule = described_class.parse("{2}{B}, Sacrifice a creature: You gain 3 life. Activate only as a sorcery.")
    expect(rule.costs).to eq("{2}{B}, Sacrifice a creature")
    expect(rule.effect_list.effects).to eq([Magic::CardParser::Effects::GainLife.new(3)])
    expect(rule.sorcery_speed).to eq(true)
  end

  it "parses removing counters, with \"and sacrifice it\" as a second cost" do
    rule = described_class.parse("Remove three quest counters from ~ and sacrifice it: You gain 3 life.")
    expect(rule.costs).to eq("Remove 3 quest counters from {this}, Sacrifice {this}")
    expect(described_class.parse("{1}, Remove a +1/+1 counter from ~: Draw a card.").costs).to eq("{1}, Remove 1 +1/+1 counters from {this}")
  end

  it "parses blight as a cost" do
    rule = described_class.parse("{1}{R}, {T}, Blight 1: ~ deals 2 damage to each opponent.")
    expect(rule.costs).to eq("{1}{R}, {T}, Blight 1")
  end

  it "parses a once-each-turn restriction" do
    rule = described_class.parse("{1}: You gain 1 life. Activate only once each turn.")
    expect(rule.once_each_turn).to eq(true)
    expect(rule.class_source("ActivatedAbility")).to include("costs \"{1}\"\n\n  once_each_turn\n")
  end

  it "reads {X} in the cost as the ability's X" do
    source = described_class.parse("{X}{R}: ~ deals X damage to any target.").class_source("ActivatedAbility")
    expect(source).to include("costs \"{X}{R}\"", "def resolve!(target:, value_for_x: 0)", "value_for_x")
  end

  it "ignores mana abilities, unknown costs and unknown effects" do
    expect(described_class.parse("{T}: Add {G}.")).to be_nil
    expect(described_class.parse("{Q}: ~ deals 1 damage to any target.")).to be_nil
    expect(described_class.parse("Remove a +2/+2 counter from ~: Draw a card.")).to be_nil
    expect(described_class.parse("Pay 2 life: Draw a card.").costs).to eq("Pay 2 life")
    expect(described_class.parse("{1}: ~ gains protection from red until end of turn.")).to be_nil
  end

  it "renders a targeted ability like a spell" do
    source = described_class.parse("{T}: ~ deals 1 damage to any target.").class_source("ActivatedAbility")
    expect(source).to eq(<<~RUBY)
      class ActivatedAbility < Magic::ActivatedAbility
        costs "{T}"

        def target_choices
          game.any_target
        end

        def resolve!(target:)
          deal_damage 1, to: target
        end
      end
    RUBY
  end

  it "gives an ability with several targets one list of choices per target" do
    source = described_class.parse("{2}, {T}: Tap target creature. Target player mills two cards.").class_source("ActivatedAbility")
    expect(source).to include("def multi_target? = true", "battlefield.creatures,\n      game.players,",
                              "tap_permanent targets[0]", "targets[1].mill(2)")
  end

  it "renders a sorcery-speed requirement" do
    source = described_class.parse("{2}{U}: Scry 1, then draw a card. Activate only as a sorcery.").class_source("ActivatedAbility")
    expect(source).to include("activate_only_as_sorcery", "class ScryChoice < Magic::Choice::Scry")
  end
end
